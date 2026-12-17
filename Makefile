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
