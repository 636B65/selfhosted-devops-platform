ENV ?= lab
ROOT = infrastructure/environments/$(ENV)
TF = tofu -chdir=$(ROOT)
AP = cd ansible && ansible-playbook -i inventories/$(ENV).json -e @inventories/vault-$(ENV).yml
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
	umask 077 && $(TF) output -json inventory > ansible/inventories/$(ENV).json
configure deploy upgrade repositories:
	$(AP) playbooks/$@.yml
backup restore verify:
	$(AP) playbooks/recovery.yml -e operation=$@ -e approval=$(APPROVE)
test: validate
	$(TF) test
	python3 -m unittest discover tests
	python3 -c "from scripts.catalog import declared; assert len(list(declared())) >= 7"
	cd ansible && molecule test
	npx --yes markdownlint-cli@0.45.0 '*.md' 'docs/*.md'
