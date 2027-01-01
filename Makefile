NAMESPACE ?= monitoring
KPS_VERSION ?= 97.3.1
LOKI_VERSION ?= 7.8.0
ALLOY_VERSION ?= 1.17.0
TEMPO_VERSION ?= 3.2.2
BLACKBOX_VERSION ?= 13.0.1

HELM ?= helm
PROMTOOL ?= promtool
AMTOOL ?= amtool
KUBECONFORM ?= kubeconform
YAMLLINT ?= yamllint
KUSTOMIZE ?= kustomize
PYTHON ?= python3

RENDER_DIR := .rendered

.PHONY: help repos install install-loki-s3 uninstall traces render lint test-rules dashboards check

help:
	@echo "make repos            Add the Prometheus and Grafana Helm repos"
	@echo "make install          Install the stack with Helm and apply rules, probes and dashboards"
	@echo "make install-loki-s3  Same, but Loki stores chunks in S3/MinIO (needs the loki-s3 Secret)"
	@echo "make traces           Send test traces with telemetrygen (through Alloy to Tempo)"
	@echo "make uninstall        Remove the Helm releases and the custom rules and dashboards"
	@echo "make lint             yamllint, helm template and kubeconform"
	@echo "make test-rules       promtool check rules and promtool test rules"
	@echo "make dashboards       Check that the dashboard JSON files parse"
	@echo "make check            Run lint, test-rules and dashboards"

repos:
	$(HELM) repo add prometheus-community https://prometheus-community.github.io/helm-charts
	$(HELM) repo add grafana https://grafana.github.io/helm-charts
	$(HELM) repo add grafana-community https://grafana-community.github.io/helm-charts
	$(HELM) repo update

install: repos
	$(HELM) upgrade --install kube-prometheus-stack prometheus-community/kube-prometheus-stack \
		--namespace $(NAMESPACE) --create-namespace --version $(KPS_VERSION) \
		-f helm/kube-prometheus-stack/values.yaml --wait
	$(HELM) upgrade --install loki grafana/loki \
		--namespace $(NAMESPACE) --create-namespace --version $(LOKI_VERSION) \
		-f helm/loki/values.yaml --wait
	$(HELM) upgrade --install alloy grafana/alloy \
		--namespace $(NAMESPACE) --version $(ALLOY_VERSION) \
		-f helm/alloy/values.yaml --wait
	$(HELM) upgrade --install tempo grafana-community/tempo \
		--namespace $(NAMESPACE) --version $(TEMPO_VERSION) \
		-f helm/tempo/values.yaml --wait
	$(HELM) upgrade --install blackbox-exporter prometheus-community/prometheus-blackbox-exporter \
		--namespace $(NAMESPACE) --version $(BLACKBOX_VERSION) \
		-f helm/blackbox-exporter/values.yaml --wait
	kubectl apply -f rules/
	kubectl apply -f probes/
	kubectl apply -k dashboards/

install-loki-s3: repos
	$(HELM) upgrade --install kube-prometheus-stack prometheus-community/kube-prometheus-stack \
		--namespace $(NAMESPACE) --create-namespace --version $(KPS_VERSION) \
		-f helm/kube-prometheus-stack/values.yaml --wait
	$(HELM) upgrade --install loki grafana/loki \
		--namespace $(NAMESPACE) --create-namespace --version $(LOKI_VERSION) \
		-f helm/loki/values.yaml -f helm/loki/values-s3.example.yaml --wait
	$(HELM) upgrade --install alloy grafana/alloy \
		--namespace $(NAMESPACE) --version $(ALLOY_VERSION) \
		-f helm/alloy/values.yaml --wait
	$(HELM) upgrade --install tempo grafana-community/tempo \
		--namespace $(NAMESPACE) --version $(TEMPO_VERSION) \
		-f helm/tempo/values.yaml --wait
	$(HELM) upgrade --install blackbox-exporter prometheus-community/prometheus-blackbox-exporter \
		--namespace $(NAMESPACE) --version $(BLACKBOX_VERSION) \
		-f helm/blackbox-exporter/values.yaml --wait
	kubectl apply -f rules/
	kubectl apply -f probes/
	kubectl apply -k dashboards/

uninstall:
	kubectl delete -k dashboards/ --ignore-not-found
	kubectl delete -f probes/ --ignore-not-found
	kubectl delete -f rules/ --ignore-not-found
	kubectl delete -f tracing/telemetrygen-job.yaml --ignore-not-found
	-$(HELM) uninstall blackbox-exporter --namespace $(NAMESPACE)
	-$(HELM) uninstall tempo --namespace $(NAMESPACE)
	-$(HELM) uninstall alloy --namespace $(NAMESPACE)
	-$(HELM) uninstall loki --namespace $(NAMESPACE)
	-$(HELM) uninstall kube-prometheus-stack --namespace $(NAMESPACE)

# Send test traces through Alloy to Tempo.
traces:
	kubectl -n $(NAMESPACE) delete job telemetrygen-traces --ignore-not-found
	kubectl apply -f tracing/telemetrygen-job.yaml
	kubectl -n $(NAMESPACE) wait --for=condition=complete job/telemetrygen-traces --timeout=120s
	kubectl -n $(NAMESPACE) logs job/telemetrygen-traces

render:
	@mkdir -p $(RENDER_DIR)
	$(HELM) template kube-prometheus-stack prometheus-community/kube-prometheus-stack \
		--namespace $(NAMESPACE) --version $(KPS_VERSION) \
		-f helm/kube-prometheus-stack/values.yaml > $(RENDER_DIR)/kube-prometheus-stack.yaml
	$(HELM) template loki grafana/loki \
		--namespace $(NAMESPACE) --version $(LOKI_VERSION) \
		-f helm/loki/values.yaml > $(RENDER_DIR)/loki.yaml
	$(HELM) template loki grafana/loki \
		--namespace $(NAMESPACE) --version $(LOKI_VERSION) \
		-f helm/loki/values.yaml -f helm/loki/values-s3.example.yaml > $(RENDER_DIR)/loki-s3.yaml
	$(HELM) template alloy grafana/alloy \
		--namespace $(NAMESPACE) --version $(ALLOY_VERSION) \
		-f helm/alloy/values.yaml > $(RENDER_DIR)/alloy.yaml
	$(HELM) template tempo grafana-community/tempo \
		--namespace $(NAMESPACE) --version $(TEMPO_VERSION) \
		-f helm/tempo/values.yaml > $(RENDER_DIR)/tempo.yaml
	$(HELM) template blackbox-exporter prometheus-community/prometheus-blackbox-exporter \
		--namespace $(NAMESPACE) --version $(BLACKBOX_VERSION) \
		-f helm/blackbox-exporter/values.yaml > $(RENDER_DIR)/blackbox-exporter.yaml
	$(KUSTOMIZE) build dashboards > $(RENDER_DIR)/dashboards.yaml

lint: render
	$(YAMLLINT) .
	$(AMTOOL) check-config alertmanager/alertmanager.yaml
	$(KUBECONFORM) -strict -summary \
		-schema-location default \
		-schema-location 'https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json' \
		$(RENDER_DIR)/kube-prometheus-stack.yaml $(RENDER_DIR)/loki.yaml $(RENDER_DIR)/loki-s3.yaml \
		$(RENDER_DIR)/alloy.yaml $(RENDER_DIR)/tempo.yaml $(RENDER_DIR)/blackbox-exporter.yaml \
		$(RENDER_DIR)/dashboards.yaml rules/*.yaml probes/*.yaml tracing/*.yaml argocd/*.yaml argocd/apps/*.yaml

test-rules:
	$(PYTHON) scripts/extract-rules.py rules $(RENDER_DIR)/rules
	$(PROMTOOL) check rules $(RENDER_DIR)/rules/*.yaml
	$(PROMTOOL) test rules tests/rules_test.yaml

dashboards:
	@for f in dashboards/*.json; do \
		$(PYTHON) -m json.tool $$f > /dev/null && echo "$$f: valid JSON"; \
	done

check: lint test-rules dashboards
