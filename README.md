# Writebook

Writebook is a collaborative writing platform that allows authors to create, edit, and share books with others.

## Testing Framework

Writebook uses a comprehensive testing framework to ensure code quality and reliability:

### Test Setup

- **RSpec**: Main testing framework for unit, integration, and system tests
- **FactoryBot**: For creating test data
- **Capybara**: For system tests that simulate user interactions
- **SimpleCov**: For tracking test coverage
- **VCR**: For recording and replaying HTTP interactions
- **WebMock**: For stubbing HTTP requests
- **DatabaseCleaner**: For maintaining a clean test database

### Running Tests

To run the full test suite:

```bash
bundle exec rspec
```

To run specific test types:

```bash
# Run only model tests
bundle exec rspec spec/models

# Run only controller tests
bundle exec rspec spec/controllers

# Run only system tests
bundle exec rspec spec/system

# Run only service tests
bundle exec rspec spec/services
```

To run a specific test file:

```bash
bundle exec rspec spec/models/book_spec.rb
```

To run a specific test (line number):

```bash
bundle exec rspec spec/models/book_spec.rb:42
```

### Test Coverage

After running the tests, a coverage report will be generated in the `coverage` directory. Open `coverage/index.html` in a browser to view the report.

### Continuous Integration

The project uses GitHub Actions for continuous integration. The CI pipeline runs:

1. **Tests**: All RSpec tests with coverage reporting
2. **Linting**: RuboCop for code style checking
3. **Security**: Brakeman for security vulnerability scanning and bundle-audit for dependency checking
4. **Deployment**: Automated deployment to the production environment (when merging to main/master)

## Test Structure

### Unit Tests

- `spec/models/`: Tests for ActiveRecord models
- `spec/services/`: Tests for service objects

### Integration Tests

- `spec/controllers/`: Tests for controllers
- `spec/requests/`: Tests for API endpoints

### System Tests

- `spec/system/`: End-to-end tests that simulate user interactions

### Support Files

- `spec/factories/`: FactoryBot factories for test data
- `spec/support/`: Helper modules and configuration

## Writing Tests

### Models

Model tests should cover:

- Validations
- Associations
- Callbacks
- Scopes
- Instance methods
- Class methods

### Controllers

Controller tests should cover:

- Authentication and authorization
- Successful responses
- Error handling
- Redirects
- Flash messages

### System Tests

System tests should cover:

- User flows (registration, login, etc.)
- CRUD operations
- Real-time collaboration
- File operations
- Search functionality
- Offline functionality
- Export features

## Best Practices

1. **Isolation**: Tests should be isolated from each other
2. **Speed**: Tests should run quickly
3. **Reliability**: Tests should not be flaky
4. **Coverage**: Aim for high test coverage
5. **Readability**: Tests should be easy to understand
6. **Maintainability**: Tests should be easy to maintain
