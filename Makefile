ENV ?= lab
ROOT = infrastructure/environments/$(ENV)
TF = tofu -chdir=$(ROOT)
AP = cd ansible && ansible-playbook -e @inventories/vault.yml
.PHONY: init validate plan apply configure deploy test backup restore verify upgrade
init:
	$(TF) init
validate:
	tofu fmt -check -recursive infrastructure
	$(TF) validate
	cd $(ROOT) && tflint
	DB_PASSWORD=test DOMAIN=example.invalid docker compose -f compose/compose.yml config -q
	cd ansible && ansible-lint --offline
	yamllint ansible compose .github .forgejo
	shellcheck scripts/monitor scripts/recovery scripts/release
	trivy config --exit-code 1 --severity HIGH,CRITICAL infrastructure
plan:
	$(TF) plan
apply:
	$(TF) apply
	umask 077 && $(TF) output -json inventory > ansible/inventories/hosts.json
configure deploy upgrade:
	$(AP) playbooks/$@.yml
backup restore verify:
	$(AP) playbooks/recovery.yml -e operation=$@ -e approval=$(APPROVE)
test: validate
	$(TF) test
	python3 -m unittest discover tests
	cd ansible && molecule test
	npx --yes markdownlint-cli@0.45.0 '*.md' 'docs/*.md'
