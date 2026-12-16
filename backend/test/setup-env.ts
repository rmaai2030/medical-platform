// Test settings. The test database is wiped on every run: never point this at real data.
process.env.NODE_ENV = 'test';
process.env.TEST_DATABASE_URL ??= 'postgresql://medical:medical_dev@localhost:5432/medical_test';
