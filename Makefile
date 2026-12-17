.PHONY: db-up db-down db-test db-reset

db-up:
	docker compose up -d postgres
	docker compose exec postgres sh -c 'until pg_isready -U ehr -d ehr; do sleep 1; done'

db-down:
	docker compose down

db-reset:
	docker compose down -v
	docker compose up -d postgres
	docker compose exec postgres sh -c 'until pg_isready -U ehr -d ehr; do sleep 1; done'

db-test:
	docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U ehr -d ehr \
		-f /tests/001_foundation_test.sql
	docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U ehr -d ehr \
		-f /tests/002_clinical_foundation_test.sql
	docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U ehr -d ehr \
		-f /tests/003_security_rbac_test.sql
	docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U ehr -d ehr \
		-f /tests/004_foundation_identity_integrity_test.sql
	docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U ehr -d ehr \
		-f /tests/005_clinical_core_test.sql
	docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U ehr -d ehr \
		-f /tests/006_nursing_care_delivery_test.sql
	docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U ehr -d ehr \
		-f /tests/007_specialty_ancillary_test.sql
	docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U ehr -d ehr \
		-f /tests/008_scheduling_cpoe_test.sql
	docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U ehr -d ehr \
		-f /tests/009_transitions_rcm_test.sql
	docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U ehr -d ehr \
		-f /tests/010_portal_interop_test.sql
	docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U ehr -d ehr \
		-f /tests/011_security_safety_governance_test.sql
	docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U ehr -d ehr \
		-f /tests/012_workforce_analytics_test.sql
	docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U ehr -d ehr \
		-f /tests/013_resilience_lifecycle_test.sql
	docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U ehr -d ehr \
		-f /tests/014_governance_validation_nfr_test.sql
	docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U ehr -d ehr \
		-f /tests/015_drug_reference_catalog_test.sql
	docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U ehr -d ehr \
		-f /tests/016_medication_safety_rules_test.sql
	docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U ehr -d ehr \
		-f /tests/017_virtual_hospital_simulation_test.sql
	docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U ehr -d ehr \
		-f /tests/018_medicinal_plant_reference_test.sql
	docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U ehr -d ehr \
		-f /tests/019_nanda_nic_noc_catalog_test.sql
