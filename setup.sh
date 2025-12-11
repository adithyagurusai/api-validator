#!/bin/bash

echo "Setting up API Validation Library project from scratch..."

# Create virtual environment
echo "Creating virtual environment..."
python3 -m venv venv
source venv/bin/activate

# Install dependencies
echo "Installing dependencies..."
pip install --upgrade pip
pip install requests

# Create the main package directory
mkdir -p api_validator/integrations

# Create .gitignore
cat > .gitignore << 'EOF'
# Python
__pycache__/
*.py[cod]
*$py.class
*.so
.Python
build/
develop-eggs/
dist/
downloads/
eggs/
.eggs/
lib/
lib64/
parts/
sdist/
var/
wheels/
*.egg-info/
.installed.cfg
*.egg
MANIFEST

# Virtual Environment
venv/
env/
ENV/
env.bak/
venv.bak/

# IDE
.vscode/
.idea/
*.swp
*.swo
*~
.DS_Store

# Database
*.db
validation.db
*.db-journal

# Logs
*.log
logs/
*.out

# Environment variables
.env
.env.local
.env.production
.env.test

# OS
.DS_Store
Thumbs.db

# Testing
.pytest_cache/
.coverage
htmlcov/
.tox/

# Distribution / packaging
.Python
build/
develop-eggs/
dist/
downloads/
eggs/
.eggs/
lib/
lib64/
parts/
sdist/
var/
wheels/
pip-wheel-metadata/
share/python-wheels/
*.egg-info/
.installed.cfg
*.egg
MANIFEST

# PyInstaller
*.manifest
*.spec

# Unit test / coverage reports
htmlcov/
.coverage
.coverage.*
.cache
nosetests.xml
coverage.xml
*.cover
*.py,cover
.hypothesis/

# Translations
*.mo
*.pot

# Django stuff:
*.log
local_settings.py
db.sqlite3
db.sqlite3-journal

# Flask stuff:
instance/
.webassets-cache

# Scrapy stuff:
.scrapy

# Sphinx documentation
docs/_build/

# PyBuilder
target/

# Jupyter Notebook
.ipynb_checkpoints

# IPython
profile_default/
ipython_config.py

# pyenv
.python-version

# pipenv
Pipfile.lock

# PEP 582
__pypackages__/

# Pyre type checker
.pyre/

# pytype static type analyzer
.pytype/

# Cython debug symbols
cython_debug/

# PyCharm
#.idea/
EOF

# Create __init__.py file
cat > api_validator/__init__.py << 'EOF'
from .validator import APIValidator
from .discovery import APIDiscoverer
from .storage import SQLiteStorage
from .cicd import validate_in_ci, register_api_for_ci, validate_multiple_apis

__version__ = "0.1.0"
__author__ = "Your Name"
__email__ = "your.email@example.com"
__license__ = "MIT"
__all__ = [
    'APIValidator', 
    'APIDiscoverer', 
    'SQLiteStorage',
    'validate_in_ci',
    'register_api_for_ci', 
    'validate_multiple_apis'
]

# Version info
VERSION = __version__
EOF

# Create models.py
cat > api_validator/models.py << 'EOF'
from dataclasses import dataclass
from typing import Dict, List, Optional
from datetime import datetime

@dataclass
class APIRegistration:
    id: str
    name: str
    base_url: str
    created_at: datetime

@dataclass
class APISpecification:
    api_id: str
    spec_json: str  # JSON string of OpenAPI spec
    version_hash: str
    created_at: datetime

@dataclass
class ValidationResult:
    id: str
    api_id: str
    result_json: str  # JSON string of validation details
    passed: bool
    created_at: datetime

@dataclass
class ValidationIssue:
    type: str  # STATUS_CODE_MISMATCH, SCHEMA_VIOLATION, etc.
    path: str  # API endpoint
    expected: str
    actual: str
    description: str
EOF

# Create storage.py
cat > api_validator/storage.py << 'EOF'
import sqlite3
import json
from datetime import datetime
from typing import Optional
from .models import APIRegistration, APISpecification, ValidationResult

class SQLiteStorage:
    def __init__(self, db_path: str = "validation.db"):
        self.db_path = db_path
        self.init_database()
    
    def init_database(self):
        """Initialize database tables"""
        with sqlite3.connect(self.db_path) as conn:
            conn.execute("""
                CREATE TABLE IF NOT EXISTS registered_apis (
                    id TEXT PRIMARY KEY,
                    name TEXT,
                    base_url TEXT,
                    created_at TIMESTAMP
                )
            """)
            
            conn.execute("""
                CREATE TABLE IF NOT EXISTS api_versions (
                    id TEXT PRIMARY KEY,
                    api_id TEXT,
                    spec_json TEXT,
                    version_hash TEXT,
                    created_at TIMESTAMP,
                    FOREIGN KEY (api_id) REFERENCES registered_apis(id)
                )
            """)
            
            conn.execute("""
                CREATE TABLE IF NOT EXISTS validation_results (
                    id TEXT PRIMARY KEY,
                    api_id TEXT,
                    result_json TEXT,
                    passed BOOLEAN,
                    created_at TIMESTAMP,
                    FOREIGN KEY (api_id) REFERENCES registered_apis(id)
                )
            """)
    
    def save_api_registration(self, registration: APIRegistration):
        """Save API registration to database"""
        with sqlite3.connect(self.db_path) as conn:
            conn.execute(
                "INSERT INTO registered_apis VALUES (?, ?, ?, ?)",
                (registration.id, registration.name, registration.base_url, registration.created_at)
            )
    
    def save_api_spec(self, spec: APISpecification):
        """Save API specification to database"""
        with sqlite3.connect(self.db_path) as conn:
            conn.execute(
                "INSERT INTO api_versions VALUES (?, ?, ?, ?, ?)",
                (None, spec.api_id, spec.spec_json, spec.version_hash, spec.created_at)
            )
    
    def save_validation_result(self, result: ValidationResult):
        """Save validation result to database"""
        with sqlite3.connect(self.db_path) as conn:
            conn.execute(
                "INSERT INTO validation_results VALUES (?, ?, ?, ?, ?)",
                (result.id, result.api_id, result.result_json, result.passed, result.created_at)
            )
    
    def get_latest_spec(self, api_id: str) -> Optional[APISpecification]:
        """Get latest specification for an API"""
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.execute(
                "SELECT api_id, spec_json, version_hash, created_at FROM api_versions WHERE api_id = ? ORDER BY created_at DESC LIMIT 1",
                (api_id,)
            )
            row = cursor.fetchone()
            if row:
                return APISpecification(
                    api_id=row[0], spec_json=row[1], version_hash=row[2], created_at=row[3]
                )
        return None
    
    def get_api_registration(self, api_id: str) -> Optional[APIRegistration]:
        """Get API registration by ID"""
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.execute(
                "SELECT id, name, base_url, created_at FROM registered_apis WHERE id = ?",
                (api_id,)
            )
            row = cursor.fetchone()
            if row:
                return APIRegistration(
                    id=row[0], name=row[1], base_url=row[2], created_at=row[3]
                )
        return None
EOF

# Create utils.py
cat > api_validator/utils.py << 'EOF'
import hashlib
import json
import uuid
from datetime import datetime
from typing import Dict, Any, Optional
import requests

def generate_uuid() -> str:
    """Generate UUID for database keys"""
    return str(uuid.uuid4())

def hash_spec(spec_dict: Dict) -> str:
    """Generate hash for specification comparison"""
    spec_str = json.dumps(spec_dict, sort_keys=True)
    return hashlib.sha256(spec_str.encode()).hexdigest()

def get_api_base_url(api_id: str) -> str:
    """Helper to get base URL from storage (implementation depends on storage access)"""
    # This will be called from validator which has access to storage
    pass

def make_api_call(method: str, url: str, payload: Optional[Dict] = None) -> requests.Response:
    """Make safe API call with timeout"""
    try:
        if method.upper() == 'GET':
            response = requests.get(url, timeout=10)
        elif method.upper() == 'POST':
            response = requests.post(url, json=payload, timeout=10)
        elif method.upper() == 'PUT':
            response = requests.put(url, json=payload, timeout=10)
        elif method.upper() == 'DELETE':
            response = requests.delete(url, timeout=10)
        else:
            response = requests.request(method, url, json=payload, timeout=10)
        return response
    except requests.exceptions.RequestException as e:
        raise Exception(f"API call failed: {str(e)}")

def validate_response_schema(actual_response: Dict, expected_schema: Dict) -> list:
    """Basic schema validation - returns list of issues"""
    issues = []
    
    if 'properties' in expected_schema:
        for prop_name, prop_schema in expected_schema['properties'].items():
            if prop_name not in actual_response:
                if prop_schema.get('required', False):
                    issues.append({
                        'type': 'MISSING_REQUIRED_FIELD',
                        'field': prop_name,
                        'description': f'Required field {prop_name} is missing'
                    })
    
    return issues
EOF

# Create discovery.py
cat > api_validator/discovery.py << 'EOF'
import requests
import json
from typing import Dict, List, Optional
from .utils import make_api_call, validate_response_schema

class APIDiscoverer:
    def discover_from_api(self, base_url: str) -> Dict:
        """Discover API structure from live endpoints"""
        spec = {
            "openapi": "3.0.0",
            "info": {
                "title": f"Discovered API from {base_url}",
                "version": "1.0.0"
            },
            "paths": {},
            "servers": [{"url": base_url}]
        }
        
        # Common API paths to try
        common_paths = [
            "/users", "/products", "/orders", "/health", 
            "/status", "/api/status", "/v1/users", "/v1/products"
        ]
        
        for path in common_paths:
            try:
                response = make_api_call("GET", f"{base_url}{path}")
                
                if response.status_code < 500:  # Endpoint exists
                    # Analyze the response to build schema
                    try:
                        response_data = response.json()
                        schema = self._infer_schema_from_response(response_data)
                        
                        spec["paths"][path] = {
                            "get": {
                                "responses": {
                                    str(response.status_code): {
                                        "description": f"Response for {path}",
                                        "content": {
                                            "application/json": {
                                                "schema": schema
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    except ValueError:
                        # Response is not JSON, skip
                        continue
            except:
                continue  # Skip if endpoint doesn't respond
        
        return spec
    
    def analyze_existing_spec(self, base_url: str, existing_spec: Dict) -> Dict:
        """Compare existing spec with live API behavior"""
        # Get current API behavior
        live_analysis = self._test_existing_spec(base_url, existing_spec)
        
        if live_analysis['accuracy'] > 0.8:  # Mostly accurate
            return {
                'action': 'validate',
                'spec': existing_spec,
                'accuracy': live_analysis['accuracy'],
                'issues': live_analysis['issues']
            }
        else:  # Needs enhancement
            enhanced_spec = self._enhance_spec_with_live_data(existing_spec, base_url)
            return {
                'action': 'enhance',
                'spec': enhanced_spec,
                'accuracy': live_analysis['accuracy'],
                'issues': live_analysis['issues']
            }
    
    def _test_existing_spec(self, base_url: str, spec: Dict) -> Dict:
        """Test how well existing spec matches live API"""
        total_endpoints = 0
        matching_endpoints = 0
        issues = []
        
        for path, path_item in spec.get('paths', {}).items():
            for method, operation in path_item.items():
                total_endpoints += 1
                
                try:
                    # Test the endpoint
                    test_response = make_api_call(method, f"{base_url}{path}")
                    
                    # Check if response matches spec
                    expected_codes = list(operation.get('responses', {}).keys())
                    if str(test_response.status_code) in expected_codes:
                        matching_endpoints += 1
                    else:
                        issues.append({
                            'type': 'STATUS_CODE_MISMATCH',
                            'path': path,
                            'method': method,
                            'expected': expected_codes,
                            'actual': test_response.status_code
                        })
                        
                except Exception as e:
                    issues.append({
                        'type': 'CONNECTION_ERROR',
                        'path': path,
                        'method': method,
                        'error': str(e)
                    })
        
        accuracy = matching_endpoints / total_endpoints if total_endpoints > 0 else 0
        
        return {
            'accuracy': accuracy,
            'issues': issues
        }
    
    def _infer_schema_from_response(self, response_data) -> Dict:
        """Infer OpenAPI schema from response data"""
        if isinstance(response_data, dict):
            properties = {}
            required_fields = []
            
            for key, value in response_data.items():
                if isinstance(value, str):
                    properties[key] = {"type": "string"}
                elif isinstance(value, int):
                    properties[key] = {"type": "integer"}
                elif isinstance(value, float):
                    properties[key] = {"type": "number"}
                elif isinstance(value, bool):
                    properties[key] = {"type": "boolean"}
                elif isinstance(value, list):
                    item_schema = {"type": "object"}  # Default assumption
                    if value and isinstance(value[0], (str, int, float, bool)):
                        item_schema = {"type": type(value[0]).__name__}
                    properties[key] = {
                        "type": "array",
                        "items": item_schema
                    }
                elif isinstance(value, dict):
                    properties[key] = self._infer_schema_from_response(value)
                
                required_fields.append(key)
            
            return {
                "type": "object",
                "properties": properties,
                "required": required_fields
            }
        elif isinstance(response_data, list):
            if response_data and isinstance(response_data[0], dict):
                return {
                    "type": "array",
                    "items": self._infer_schema_from_response(response_data[0])
                }
            else:
                return {"type": "array", "items": {"type": "object"}}
        else:
            return {"type": "object"}
    
    def _enhance_spec_with_live_data(self, existing_spec: Dict, base_url: str) -> Dict:
        """Enhance existing spec with live API data"""
        # For now, return the existing spec with live data validation
        # In future, could merge live findings with existing spec
        return existing_spec
EOF

# Create validator.py
cat > api_validator/validator.py << 'EOF'
import json
from datetime import datetime
from typing import Dict, Optional, List
from .storage import SQLiteStorage
from .discovery import APIDiscoverer
from .utils import generate_uuid, hash_spec, make_api_call, validate_response_schema
from .models import APIRegistration, APISpecification, ValidationResult

class APIValidator:
    def __init__(self, db_path: str = "validation.db"):
        self.storage = SQLiteStorage(db_path)
        self.discoverer = APIDiscoverer()
    
    def register_api(self, name: str, base_url: str, existing_spec: Optional[Dict] = None):
        """
        Register an API for validation.
        
        Args:
            name: Name of the API
            base_url: Base URL of the API
            existing_spec: Optional existing OpenAPI specification
            
        Returns:
            api_id: Unique identifier for the registered API
        """
        api_id = generate_uuid()
        
        # Create API registration
        registration = APIRegistration(
            id=api_id,
            name=name,
            base_url=base_url,
            created_at=datetime.now()
        )
        
        # Save registration
        self.storage.save_api_registration(registration)
        
        # Handle specification based on whether existing spec was provided
        if existing_spec:
            # Analyze and potentially enhance existing spec
            spec_analysis = self.discoverer.analyze_existing_spec(base_url, existing_spec)
            spec_to_use = spec_analysis['spec']
        else:
            # Discover API structure from live endpoints
            spec_to_use = self.discoverer.discover_from_api(base_url)
        
        # Save the specification
        spec_hash = hash_spec(spec_to_use)
        api_spec = APISpecification(
            api_id=api_id,
            spec_json=json.dumps(spec_to_use),
            version_hash=spec_hash,
            created_at=datetime.now()
        )
        
        self.storage.save_api_spec(api_spec)
        
        return api_id
    
    def validate_api(self, api_id: str) -> Dict:
        """
        Validate the current API behavior against stored specification.
        
        Args:
            api_id: ID of the API to validate
            
        Returns:
            Validation result with pass/fail status and details
        """
        # Get the stored specification
        stored_spec = self.storage.get_latest_spec(api_id)
        if not stored_spec:
            raise ValueError(f"No specification found for API ID: {api_id}")
        
        api_registration = self.storage.get_api_registration(api_id)
        if not api_registration:
            raise ValueError(f"No registration found for API ID: {api_id}")
        
        # Parse the stored spec
        spec = json.loads(stored_spec.spec_json)
        
        # Run validation tests
        validation_result = self._run_validation_tests(api_registration.base_url, spec)
        
        # Create validation result record
        result_id = generate_uuid()
        result_record = ValidationResult(
            id=result_id,
            api_id=api_id,
            result_json=json.dumps(validation_result),
            passed=validation_result['passed'],
            created_at=datetime.now()
        )
        
        # Save validation result
        self.storage.save_validation_result(result_record)
        
        return validation_result
    
    def _run_validation_tests(self, base_url: str, spec: Dict) -> Dict:
        """
        Run comprehensive validation tests against the API specification.
        
        Args:
            base_url: Base URL of the API to test
            spec: OpenAPI specification to validate against
            
        Returns:
            Validation result dictionary
        """
        validation_report = {
            "timestamp": datetime.now().isoformat(),
            "passed": True,
            "violations": [],
            "endpoints_tested": [],
            "summary": {
                "total_endpoints": 0,
                "passing_endpoints": 0,
                "failing_endpoints": 0,
                "total_violations": 0
            }
        }
        
        paths = spec.get('paths', {})
        validation_report["summary"]["total_endpoints"] = len(paths)
        
        for path, path_item in paths.items():
            for method, operation in path_item.items():
                endpoint_url = f"{base_url.rstrip('/')}{path}"
                
                # Test the endpoint
                test_result = self._test_endpoint_contract(endpoint_url, method, operation)
                
                if test_result['compliant']:
                    validation_report["summary"]["passing_endpoints"] += 1
                    status = "PASS"
                else:
                    validation_report["passed"] = False
                    validation_report["summary"]["failing_endpoints"] += 1
                    status = "FAIL"
                    validation_report["violations"].extend(test_result['issues'])
                
                validation_report["endpoints_tested"].append({
                    "path": path,
                    "method": method,
                    "url": endpoint_url,
                    "status": status
                })
        
        # Update total violations count
        validation_report["summary"]["total_violations"] = len(validation_report["violations"])
        
        return validation_report
    
    def _test_endpoint_contract(self, endpoint_url: str, method: str, expected_operation: Dict) -> Dict:
        """
        Test specific endpoint against its expected contract.
        
        Args:
            endpoint_url: Full URL of the endpoint
            method: HTTP method (GET, POST, etc.)
            expected_operation: Expected operation from OpenAPI spec
            
        Returns:
            Test result with compliance status and issues
        """
        try:
            # Generate test data if needed for non-GET methods
            test_payload = self._generate_test_payload(expected_operation)
            
            # Make the API call
            response = make_api_call(method, endpoint_url, test_payload)
            
            # Validate response status code
            issues = []
            
            # Check status code compliance
            expected_status_codes = list(expected_operation.get('responses', {}).keys())
            actual_status_code = str(response.status_code)
            
            if actual_status_code not in expected_status_codes:
                issues.append({
                    "type": "STATUS_CODE_MISMATCH",
                    "path": endpoint_url,
                    "method": method,
                    "expected": expected_status_codes,
                    "actual": actual_status_code,
                    "description": f"Expected status codes {expected_status_codes}, got {actual_status_code}"
                })
            
            # Check response schema if it's JSON
            if 'application/json' in response.headers.get('content-type', ''):
                try:
                    response_json = response.json()
                    
                    # Get expected schema for this status code
                    expected_responses = expected_operation.get('responses', {})
                    if actual_status_code in expected_responses:
                        response_spec = expected_responses[actual_status_code]
                        content_spec = response_spec.get('content', {}).get('application/json', {})
                        
                        if 'schema' in content_spec:
                            expected_schema = content_spec['schema']
                            schema_issues = validate_response_schema(response_json, expected_schema)
                            issues.extend(schema_issues)
                            
                except ValueError:
                    # Response is not JSON, but spec expects JSON
                    issues.append({
                        "type": "CONTENT_TYPE_MISMATCH",
                        "path": endpoint_url,
                        "method": method,
                        "expected": "application/json",
                        "actual": response.headers.get('content-type', 'unknown'),
                        "description": "Expected JSON response but got non-JSON content"
                    })
            
            return {
                "compliant": len(issues) == 0,
                "issues": issues,
                "response_time": response.elapsed.total_seconds() if hasattr(response, 'elapsed') else 0
            }
            
        except Exception as e:
            return {
                "compliant": False,
                "issues": [{
                    "type": "CONNECTION_ERROR",
                    "path": endpoint_url,
                    "method": method,
                    "error": str(e),
                    "description": f"Failed to connect to endpoint: {str(e)}"
                }],
                "response_time": 0
            }
    
    def _generate_test_payload(self, operation: Dict) -> Optional[Dict]:
        """
        Generate test payload for non-GET requests based on schema.
        
        Args:
            operation: OpenAPI operation definition
            
        Returns:
            Test payload dictionary or None for GET requests
        """
        method = operation.get('method', '').upper()
        
        # Only generate payloads for methods that typically have bodies
        if method in ['GET', 'DELETE', 'HEAD', 'OPTIONS']:
            return None
        
        # Check for request body schema
        request_body = operation.get('requestBody', {})
        content = request_body.get('content', {})
        
        if 'application/json' in content:
            schema = content['application/json'].get('schema', {})
            if schema:
                return self._generate_data_from_schema(schema)
        
        return None
    
    def _generate_data_from_schema(self, schema: Dict) -> Dict:
        """
        Generate sample data based on OpenAPI schema.
        
        Args:
            schema: OpenAPI schema definition
            
        Returns:
            Sample data matching the schema
        """
        result = {}
        
        if schema.get('type') == 'object':
            properties = schema.get('properties', {})
            for prop_name, prop_schema in properties.items():
                result[prop_name] = self._generate_value_for_type(prop_schema)
        
        return result
    
    def _generate_value_for_type(self, schema: Dict) -> any:
        """
        Generate a sample value based on schema type.
        
        Args:
            schema: Property schema
            
        Returns:
            Sample value matching the type
        """
        prop_type = schema.get('type')
        
        if prop_type == 'string':
            format_type = schema.get('format')
            if format_type == 'email':
                return "test@example.com"
            elif format_type == 'date':
                return "2024-01-01"
            elif format_type == 'date-time':
                return "2024-01-01T10:00:00Z"
            else:
                return "sample_string"
        elif prop_type == 'integer':
            return 123
        elif prop_type == 'number':
            return 45.67
        elif prop_type == 'boolean':
            return True
        elif prop_type == 'array':
            items_schema = schema.get('items', {})
            if items_schema:
                return [self._generate_value_for_type(items_schema)]
            else:
                return []
        elif prop_type == 'object':
            return self._generate_data_from_schema(schema)
        else:
            return "default_value"
    
    def get_validation_history(self, api_id: str, limit: int = 10) -> List[Dict]:
        """
        Get validation history for an API.
        
        Args:
            api_id: ID of the API
            limit: Maximum number of results to return
            
        Returns:
            List of validation results
        """
        # This would be implemented with a storage method to fetch history
        # For now, return empty list - would need to add this to storage.py
        return []
    
    def get_api_status(self, api_id: str) -> Dict:
        """
        Get current status of an API.
        
        Args:
            api_id: ID of the API
            
        Returns:
            API status information
        """
        registration = self.storage.get_api_registration(api_id)
        if not registration:
            raise ValueError(f"API not found: {api_id}")
        
        latest_spec = self.storage.get_latest_spec(api_id)
        latest_result = self._get_latest_validation_result(api_id)
        
        return {
            "api_id": api_id,
            "name": registration.name,
            "base_url": registration.base_url,
            "has_specification": latest_spec is not None,
            "last_validated": latest_result.created_at if latest_result else None,
            "last_validation_passed": latest_result.passed if latest_result else None,
            "created_at": registration.created_at
        }
    
    def _get_latest_validation_result(self, api_id: str) -> Optional[ValidationResult]:
        """
        Get the latest validation result for an API.
        This would need to be added to storage.py for full implementation.
        """
        # This is a simplified version - would need proper storage method
        # For now, return None - this would be implemented in storage.py
        return None

# Example usage function
def example_usage():
    """
    Example of how to use the APIValidator
    """
    # Create validator instance
    validator = APIValidator()
    
    # Register an API (with or without existing documentation)
    api_id = validator.register_api(
        name="Test API",
        base_url="https://jsonplaceholder.typicode.com",
        # existing_spec=your_openapi_spec  # Optional
    )
    
    # Validate the API against its specification
    result = validator.validate_api(api_id)
    
    print(f"Validation passed: {result['passed']}")
    print(f"Total violations: {result['summary']['total_violations']}")
    
    return result

if __name__ == "__main__":
    example_usage()
EOF

# Create cicd.py
cat > api_validator/cicd.py << 'EOF'
import os
import sys
import json
from typing import Dict, List, Optional
from .validator import APIValidator
from .storage import SQLiteStorage

def validate_in_ci(api_id: str, db_path: str = "validation.db", fail_on_violations: bool = True) -> Dict:
    """
    Validate API as part of CI/CD pipeline.
    
    Args:
        api_id: ID of the API to validate
        db_path: Path to validation database
        fail_on_violations: Whether to exit with error code on violations
        
    Returns:
        Validation result dictionary
    """
    validator = APIValidator(db_path)
    
    try:
        result = validator.validate_api(api_id)
        
        # Print validation summary
        print(f"API Validation Summary:")
        print(f"  Passed: {result['passed']}")
        print(f"  Total Endpoints: {result['summary']['total_endpoints']}")
        print(f"  Passing Endpoints: {result['summary']['passing_endpoints']}")
        print(f"  Failing Endpoints: {result['summary']['failing_endpoints']}")
        print(f"  Total Violations: {result['summary']['total_violations']}")
        
        if result['violations']:
            print(f"\nViolations found:")
            for i, violation in enumerate(result['violations'], 1):
                print(f"  {i}. {violation.get('type', 'UNKNOWN')}: {violation.get('description', '')}")
                print(f"     Path: {violation.get('path', '')}")
        
        # Exit with error if violations found and fail_on_violations is True
        if fail_on_violations and not result['passed']:
            print(f"\n❌ API validation failed! Blocking deployment.")
            sys.exit(1)
        
        if result['passed']:
            print(f"\n✅ API validation passed! Safe to deploy.")
        else:
            print(f"\n⚠️  API validation completed with warnings (fail_on_violations=False).")
        
        return result
        
    except Exception as e:
        print(f"❌ Error during API validation: {str(e)}")
        if fail_on_violations:
            sys.exit(1)
        else:
            return {"passed": False, "error": str(e)}

def register_api_for_ci(name: str, base_url: str, existing_spec: Optional[Dict] = None, db_path: str = "validation.db") -> str:
    """
    Register an API for CI/CD validation.
    
    Args:
        name: Name of the API
        base_url: Base URL of the API
        existing_spec: Optional existing OpenAPI spec
        db_path: Path to validation database
        
    Returns:
        API ID for future validation
    """
    validator = APIValidator(db_path)
    api_id = validator.register_api(name, base_url, existing_spec)
    
    print(f"✅ API registered successfully!")
    print(f"   Name: {name}")
    print(f"   Base URL: {base_url}")
    print(f"   API ID: {api_id}")
    
    return api_id

def get_api_status_for_ci(api_id: str, db_path: str = "validation.db") -> Dict:
    """
    Get API status for CI/CD pipeline.
    
    Args:
        api_id: ID of the API to check
        db_path: Path to validation database
        
    Returns:
        API status information
    """
    validator = APIValidator(db_path)
    try:
        status = validator.get_api_status(api_id)
        
        print(f"API Status for {status['name']}:")
        print(f"  API ID: {status['api_id']}")
        print(f"  Base URL: {status['base_url']}")
        print(f"  Has Specification: {status['has_specification']}")
        print(f"  Last Validated: {status['last_validated']}")
        print(f"  Last Validation Passed: {status['last_validation_passed']}")
        
        return status
    except Exception as e:
        print(f"❌ Error getting API status: {str(e)}")
        return {"error": str(e)}

def validate_multiple_apis(api_ids: List[str], db_path: str = "validation.db", fail_on_any_violation: bool = True) -> Dict:
    """
    Validate multiple APIs in a single CI/CD run.
    
    Args:
        api_ids: List of API IDs to validate
        db_path: Path to validation database
        fail_on_any_violation: Whether to fail if any API has violations
        
    Returns:
        Combined validation results
    """
    validator = APIValidator(db_path)
    results = {}
    all_passed = True
    
    print(f"Validating {len(api_ids)} APIs...")
    
    for api_id in api_ids:
        print(f"\nValidating API: {api_id}")
        try:
            result = validator.validate_api(api_id)
            results[api_id] = result
            all_passed = all_passed and result['passed']
            
            status = "✅ PASS" if result['passed'] else "❌ FAIL"
            print(f"  Status: {status}")
            print(f"  Violations: {result['summary']['total_violations']}")
            
        except Exception as e:
            print(f"  ❌ Error validating API {api_id}: {str(e)}")
            results[api_id] = {"passed": False, "error": str(e)}
            all_passed = False
    
    summary = {
        "total_apis": len(api_ids),
        "passed_apis": sum(1 for r in results.values() if r.get('passed', False)),
        "failed_apis": sum(1 for r in results.values() if not r.get('passed', True)),
        "all_passed": all_passed,
        "results": results
    }
    
    print(f"\n📊 CI/CD Validation Summary:")
    print(f"  Total APIs: {summary['total_apis']}")
    print(f"  Passed: {summary['passed_apis']}")
    print(f"  Failed: {summary['failed_apis']}")
    
    if not all_passed and fail_on_any_violation:
        print(f"\n❌ CI/CD validation failed! Blocking deployment.")
        sys.exit(1)
    elif all_passed:
        print(f"\n✅ All APIs validated successfully! Safe to deploy.")
    else:
        print(f"\n⚠️  Some APIs had violations, but continuing (fail_on_any_violation=False).")
    
    return summary

def setup_ci_environment(db_path: str = "validation.db") -> APIValidator:
    """
    Setup validation environment for CI/CD.
    
    Args:
        db_path: Path to validation database
        
    Returns:
        Configured APIValidator instance
    """
    # Ensure database directory exists
    os.makedirs(os.path.dirname(os.path.abspath(db_path)) if os.path.dirname(db_path) else '.', exist_ok=True)
    
    validator = APIValidator(db_path)
    print(f"✅ CI/CD environment setup complete!")
    print(f"   Database: {db_path}")
    
    return validator

# Example CI/CD usage
def example_ci_usage():
    """
    Example of CI/CD integration usage
    """
    print("=== CI/CD Integration Example ===")
    
    # Setup environment
    validator = setup_ci_environment()
    
    # Register an API (in real CI, this would be pre-registered)
    # api_id = register_api_for_ci("Test API", "https://jsonplaceholder.typicode.com")
    # For this example, assume we have an existing api_id
    api_id = "example-api-id"
    
    # Validate in CI/CD context
    result = validate_in_ci(api_id, fail_on_violations=True)
    
    return result

if __name__ == "__main__":
    example_ci_usage()
EOF

# Create cli.py
cat > api_validator/cli.py << 'EOF'
import argparse
import sys
import json
from typing import Dict, List
from .validator import APIValidator
from .cicd import validate_in_ci, register_api_for_ci, get_api_status_for_ci, validate_multiple_apis

def create_parser():
    """Create argument parser for CLI commands."""
    parser = argparse.ArgumentParser(description='API Validation Library CLI')
    parser.add_argument('--db-path', default='validation.db', help='Path to validation database')
    
    subparsers = parser.add_subparsers(dest='command', help='Available commands')
    
    # Register command
    register_parser = subparsers.add_parser('register', help='Register an API for validation')
    register_parser.add_argument('--name', required=True, help='Name of the API')
    register_parser.add_argument('--base-url', required=True, help='Base URL of the API')
    register_parser.add_argument('--spec-file', help='Path to existing OpenAPI spec file')
    
    # Validate command
    validate_parser = subparsers.add_parser('validate', help='Validate an API')
    validate_parser.add_argument('--api-id', required=True, help='API ID to validate')
    validate_parser.add_argument('--fail-on-violations', action='store_true', 
                                help='Exit with error code if violations found')
    
    # Status command
    status_parser = subparsers.add_parser('status', help='Get API status')
    status_parser.add_argument('--api-id', required=True, help='API ID to check')
    
    # Batch validate command
    batch_parser = subparsers.add_parser('batch-validate', help='Validate multiple APIs')
    batch_parser.add_argument('--api-ids', nargs='+', required=True, help='API IDs to validate')
    batch_parser.add_argument('--fail-on-any-violation', action='store_true',
                             help='Exit with error if any API has violations')
    
    return parser

def load_spec_from_file(spec_file: str) -> Dict:
    """Load OpenAPI specification from file."""
    if spec_file:
        with open(spec_file, 'r') as f:
            return json.load(f)
    return None

def handle_register(args):
    """Handle register command."""
    spec = load_spec_from_file(args.spec_file) if args.spec_file else None
    
    api_id = register_api_for_ci(
        name=args.name,
        base_url=args.base_url,
        existing_spec=spec,
        db_path=args.db_path
    )
    
    print(f"API registered successfully! Use this ID: {api_id}")

def handle_validate(args):
    """Handle validate command."""
    result = validate_in_ci(
        api_id=args.api_id,
        db_path=args.db_path,
        fail_on_violations=args.fail_on_violations
    )
    
    return result

def handle_status(args):
    """Handle status command."""
    status = get_api_status_for_ci(
        api_id=args.api_id,
        db_path=args.db_path
    )
    
    return status

def handle_batch_validate(args):
    """Handle batch validate command."""
    summary = validate_multiple_apis(
        api_ids=args.api_ids,
        db_path=args.db_path,
        fail_on_any_violation=args.fail_on_any_violation
    )
    
    return summary

def main():
    """Main CLI entry point."""
    parser = create_parser()
    args = parser.parse_args()
    
    if not args.command:
        parser.print_help()
        sys.exit(1)
    
    try:
        if args.command == 'register':
            handle_register(args)
        elif args.command == 'validate':
            handle_validate(args)
        elif args.command == 'status':
            handle_status(args)
        elif args.command == 'batch-validate':
            handle_batch_validate(args)
        else:
            parser.print_help()
            sys.exit(1)
            
    except KeyboardInterrupt:
        print("\nOperation cancelled by user.")
        sys.exit(0)
    except Exception as e:
        print(f"Error: {str(e)}", file=sys.stderr)
        sys.exit(1)

if __name__ == "__main__":
    main()
EOF

# Create FastAPI integration
cat > api_validator/integrations/fastapi.py << 'EOF'
from fastapi import FastAPI, HTTPException, Depends
from fastapi.responses import JSONResponse
from typing import Dict, Optional
import asyncio
from ..validator import APIValidator
from ..storage import SQLiteStorage

class FastAPIValidator:
    """FastAPI-specific integration for API validation."""
    
    def __init__(self, app: FastAPI, db_path: str = "validation.db"):
        self.app = app
        self.validator = APIValidator(db_path)
        self._setup_routes()
    
    def _setup_routes(self):
        """Setup validation routes for FastAPI app."""
        
        @self.app.get("/health/validation", tags=["validation"])
        async def validation_health():
            """Check if validation service is available."""
            return {"status": "ok", "service": "api-validation"}
        
        @self.app.post("/api/validate/{api_id}", tags=["validation"])
        async def validate_api_endpoint(api_id: str):
            """Validate a registered API."""
            try:
                result = self.validator.validate_api(api_id)
                status_code = 200 if result['passed'] else 422  # 422 for validation errors
                return JSONResponse(content=result, status_code=status_code)
            except ValueError as e:
                raise HTTPException(status_code=404, detail=str(e))
            except Exception as e:
                raise HTTPException(status_code=500, detail=f"Validation error: {str(e)}")
        
        @self.app.post("/api/register", tags=["validation"])
        async def register_api_endpoint(
            name: str, 
            base_url: str, 
            existing_spec: Optional[Dict] = None
        ):
            """Register an API for validation."""
            try:
                api_id = self.validator.register_api(name, base_url, existing_spec)
                return {"api_id": api_id, "message": "API registered successfully"}
            except Exception as e:
                raise HTTPException(status_code=500, detail=f"Registration error: {str(e)}")
        
        @self.app.get("/api/status/{api_id}", tags=["validation"])
        async def api_status_endpoint(api_id: str):
            """Get status of a registered API."""
            try:
                status = self.validator.get_api_status(api_id)
                return status
            except ValueError as e:
                raise HTTPException(status_code=404, detail=str(e))
            except Exception as e:
                raise HTTPException(status_code=500, detail=f"Status error: {str(e)}")

def fastapi_middleware_validator(app: FastAPI, db_path: str = "validation.db"):
    """
    Add validation capabilities to FastAPI app using middleware approach.
    
    Args:
        app: FastAPI application instance
        db_path: Path to validation database
    """
    validator = APIValidator(db_path)
    
    # Add validation routes to the app
    @app.get("/_validation/health", include_in_schema=False)
    async def validation_health():
        return {"status": "validation service active"}
    
    @app.get("/_validation/api/{api_id}", include_in_schema=False)
    async def validate_current_api(api_id: str):
        try:
            result = validator.validate_api(api_id)
            return result
        except Exception as e:
            raise HTTPException(status_code=500, detail=str(e))

def add_validation_endpoints(app: FastAPI, prefix: str = "/validation", db_path: str = "validation.db"):
    """
    Add validation endpoints to existing FastAPI app.
    
    Args:
        app: FastAPI application instance
        prefix: URL prefix for validation endpoints
        db_path: Path to validation database
    """
    validator = APIValidator(db_path)
    
    @app.get(f"{prefix}/health")
    async def validation_service_health():
        return {"status": "ok", "service": "api-validation", "prefix": prefix}
    
    @app.post(f"{prefix}/validate/{{api_id}}")
    async def validate_api_endpoint(api_id: str):
        try:
            result = validator.validate_api(api_id)
            status_code = 200 if result['passed'] else 422
            return JSONResponse(content=result, status_code=status_code)
        except ValueError as e:
            raise HTTPException(status_code=404, detail=str(e))
        except Exception as e:
            raise HTTPException(status_code=500, detail=str(e))
    
    @app.post(f"{prefix}/register")
    async def register_api_endpoint(
        name: str, 
        base_url: str, 
        existing_spec: Optional[Dict] = None
    ):
        try:
            api_id = validator.register_api(name, base_url, existing_spec)
            return {"api_id": api_id, "message": "API registered successfully"}
        except Exception as e:
            raise HTTPException(status_code=500, detail=str(e))

# Example usage function
def example_fastapi_integration():
    """
    Example of how to integrate with FastAPI
    """
    from fastapi import FastAPI
    
    app = FastAPI(title="My API with Validation")
    
    # Method 1: Using FastAPIValidator class
    # validator = FastAPIValidator(app)
    
    # Method 2: Using middleware function
    # fastapi_middleware_validator(app)
    
    # Method 3: Adding endpoints with custom prefix
    # add_validation_endpoints(app, prefix="/api/validation")
    
    @app.get("/")
    def read_root():
        return {"Hello": "World"}
    
    return app

if __name__ == "__main__":
    example_fastapi_integration()
EOF

# Create Flask integration
cat > api_validator/integrations/flask.py << 'EOF'
from flask import Flask, request, jsonify, Blueprint
from typing import Dict, Optional, Any
from ..validator import APIValidator

class FlaskValidator:
    """Flask-specific integration for API validation."""
    
    def __init__(self, app: Flask = None, db_path: str = "validation.db"):
        self.validator = APIValidator(db_path)
        if app:
            self.init_app(app)
    
    def init_app(self, app: Flask):
        """Initialize Flask app with validation routes."""
        # Add validation routes
        @app.route('/validation/health', methods=['GET'])
        def validation_health():
            return jsonify({"status": "ok", "service": "api-validation"})
        
        @app.route('/validation/api/<api_id>', methods=['POST'])
        def validate_api_endpoint(api_id: str):
            try:
                result = self.validator.validate_api(api_id)
                status_code = 200 if result['passed'] else 422
                return jsonify(result), status_code
            except ValueError as e:
                return jsonify({"error": str(e)}), 404
            except Exception as e:
                return jsonify({"error": f"Validation error: {str(e)}"}), 500
        
        @app.route('/validation/register', methods=['POST'])
        def register_api_endpoint():
            try:
                data = request.get_json()
                name = data.get('name')
                base_url = data.get('base_url')
                existing_spec = data.get('existing_spec')
                
                if not name or not base_url:
                    return jsonify({"error": "name and base_url are required"}), 400
                
                api_id = self.validator.register_api(name, base_url, existing_spec)
                return jsonify({"api_id": api_id, "message": "API registered successfully"}), 201
            except Exception as e:
                return jsonify({"error": f"Registration error: {str(e)}"}), 500
        
        @app.route('/validation/status/<api_id>', methods=['GET'])
        def api_status_endpoint(api_id: str):
            try:
                status = self.validator.get_api_status(api_id)
                return jsonify(status), 200
            except ValueError as e:
                return jsonify({"error": str(e)}), 404
            except Exception as e:
                return jsonify({"error": f"Status error: {str(e)}"}), 500

def create_validation_blueprint(db_path: str = "validation.db") -> Blueprint:
    """
    Create a Flask blueprint with validation routes.
    
    Args:
        db_path: Path to validation database
        
    Returns:
        Flask Blueprint with validation routes
    """
    validator = APIValidator(db_path)
    bp = Blueprint('validation', __name__, url_prefix='/validation')
    
    @bp.route('/health', methods=['GET'])
    def health():
        return jsonify({"status": "ok", "service": "api-validation"})
    
    @bp.route('/api/<api_id>', methods=['POST'])
    def validate_api(api_id: str):
        try:
            result = validator.validate_api(api_id)
            status_code = 200 if result['passed'] else 422
            return jsonify(result), status_code
        except ValueError as e:
            return jsonify({"error": str(e)}), 404
        except Exception as e:
            return jsonify({"error": f"Validation error: {str(e)}"}), 500
    
    @bp.route('/register', methods=['POST'])
    def register_api():
        try:
            data = request.get_json()
            name = data.get('name')
            base_url = data.get('base_url')
            existing_spec = data.get('existing_spec')
            
            if not name or not base_url:
                return jsonify({"error": "name and base_url are required"}), 400
            
            api_id = validator.register_api(name, base_url, existing_spec)
            return jsonify({"api_id": api_id, "message": "API registered successfully"}), 201
        except Exception as e:
            return jsonify({"error": f"Registration error: {str(e)}"}), 500
    
    @bp.route('/status/<api_id>', methods=['GET'])
    def api_status(api_id: str):
        try:
            status = validator.get_api_status(api_id)
            return jsonify(status), 200
        except ValueError as e:
            return jsonify({"error": str(e)}), 404
        except Exception as e:
            return jsonify({"error": f"Status error: {str(e)}"}), 500
    
    return bp

def flask_middleware_validator(app: Flask, db_path: str = "validation.db"):
    """
    Add validation capabilities to Flask app.
    
    Args:
        app: Flask application instance
        db_path: Path to validation database
    """
    validator = APIValidator(db_path)
    
    @app.route('/_validation/health', methods=['GET'])
    def validation_health():
        return jsonify({"status": "validation service active"})

# Example usage function
def example_flask_integration():
    """
    Example of how to integrate with Flask
    """
    from flask import Flask
    
    app = Flask(__name__)
    
    # Method 1: Using FlaskValidator class
    # flask_validator = FlaskValidator(app)
    
    # Method 2: Using blueprint
    validation_bp = create_validation_blueprint()
    app.register_blueprint(validation_bp)
    
    @app.route('/')
    def hello():
        return {"message": "Hello World"}
    
    return app

if __name__ == "__main__":
    example_flask_integration()
EOF

# Create Django integration
cat > api_validator/integrations/django.py << 'EOF'
"""
Django integration for API Validation Library.
Note: This requires Django to be installed and configured.
"""

from typing import Dict, Optional
import json
from django.http import JsonResponse
from django.views.decorators.csrf import csrf_exempt
from django.views.decorators.http import require_http_methods
from django.urls import path
from ..validator import APIValidator

# Global validator instance (in production, use Django's settings)
_validator = None

def get_validator(db_path: str = "validation.db"):
    """Get or create validator instance."""
    global _validator
    if _validator is None:
        _validator = APIValidator(db_path)
    return _validator

@csrf_exempt
@require_http_methods(["POST"])
def validate_api_view(request, api_id):
    """
    Django view to validate an API.
    
    Args:
        request: Django HTTP request
        api_id: API ID to validate
        
    Returns:
        JsonResponse with validation results
    """
    try:
        validator = get_validator()
        result = validator.validate_api(api_id)
        status_code = 200 if result['passed'] else 422
        return JsonResponse(result, status=status_code)
    except ValueError as e:
        return JsonResponse({"error": str(e)}, status=404)
    except Exception as e:
        return JsonResponse({"error": f"Validation error: {str(e)}"}, status=500)

@csrf_exempt
@require_http_methods(["POST"])
def register_api_view(request):
    """
    Django view to register an API.
    
    Args:
        request: Django HTTP request
        
    Returns:
        JsonResponse with registration result
    """
    try:
        data = json.loads(request.body)
        name = data.get('name')
        base_url = data.get('base_url')
        existing_spec = data.get('existing_spec')
        
        if not name or not base_url:
            return JsonResponse({"error": "name and base_url are required"}, status=400)
        
        validator = get_validator()
        api_id = validator.register_api(name, base_url, existing_spec)
        return JsonResponse({"api_id": api_id, "message": "API registered successfully"}, status=201)
    except json.JSONDecodeError:
        return JsonResponse({"error": "Invalid JSON in request body"}, status=400)
    except Exception as e:
        return JsonResponse({"error": f"Registration error: {str(e)}"}, status=500)

@require_http_methods(["GET"])
def api_status_view(request, api_id):
    """
    Django view to get API status.
    
    Args:
        request: Django HTTP request
        api_id: API ID to check status for
        
    Returns:
        JsonResponse with status information
    """
    try:
        validator = get_validator()
        status = validator.get_api_status(api_id)
        return JsonResponse(status)
    except ValueError as e:
        return JsonResponse({"error": str(e)}, status=404)
    except Exception as e:
        return JsonResponse({"error": f"Status error: {str(e)}"}, status=500)

@require_http_methods(["GET"])
def health_view(request):
    """
    Django view to check validation service health.
    
    Args:
        request: Django HTTP request
        
    Returns:
        JsonResponse with health status
    """
    return JsonResponse({"status": "ok", "service": "api-validation"})

def get_validation_urls(db_path: str = "validation.db"):
    """
    Get URL patterns for validation views.
    
    Args:
        db_path: Path to validation database
        
    Returns:
        List of Django URL patterns
    """
    from django.urls import path
    
    # Set the global validator with the correct db path
    global _validator
    _validator = APIValidator(db_path)
    
    return [
        path('validation/health/', health_view, name='validation-health'),
        path('validation/api/<str:api_id>/', validate_api_view, name='validate-api'),
        path('validation/register/', register_api_view, name='register-api'),
        path('validation/status/<str:api_id>/', api_status_view, name='api-status'),
    ]

class DjangoValidatorMiddleware:
    """
    Django middleware class for validation integration.
    """
    
    def __init__(self, get_response):
        self.get_response = get_response
        self.validator = get_validator()

    def __call__(self, request):
        # Add validation capabilities to request if needed
        # This is a basic implementation - extend as needed
        response = self.get_response(request)
        return response

# Django management command example (would go in management/commands/validate_api.py)
"""
# In your Django app, create management/commands/validate_api.py:

from django.core.management.base import BaseCommand
from api_validator.cicd import validate_in_ci

class Command(BaseCommand):
    help = 'Validate registered APIs'

    def add_arguments(self, parser):
        parser.add_argument('--api-id', type=str, required=True, help='API ID to validate')
        parser.add_argument('--db-path', type=str, default='validation.db', help='Path to validation database')

    def handle(self, *args, **options):
        result = validate_in_ci(
            api_id=options['api_id'],
            db_path=options['db_path'],
            fail_on_violations=False  # Don't fail in management command by default
        )
        
        self.stdout.write(
            self.style.SUCCESS(f'Validation completed. Passed: {result["passed"]}')
        )
"""

# Example usage function
def example_django_integration():
    """
    Example of Django integration (conceptual).
    In practice, this would be used within a Django project.
    """
    print("Django integration provides:")
    print("- Validation views for Django URLs")
    print("- Management commands for validation")
    print("- Middleware for request/response validation")
    print("- Easy integration with Django projects")

if __name__ == "__main__":
    example_django_integration()
EOF

# Create setup.py
cat > setup.py << 'EOF'
from setuptools import setup, find_packages

with open("README.md", "r", encoding="utf-8") as fh:
    long_description = fh.read()

with open("requirements.txt", "r", encoding="utf-8") as fh:
    requirements = [line.strip() for line in fh if line.strip() and not line.startswith("#")]

setup(
    name="api-validator",
    version="0.1.0",
    author="Your Name",
    author_email="your.email@example.com",
    description="A library for discovering, documenting, and validating REST APIs to prevent breaking changes",
    long_description=long_description,
    long_description_content_type="text/markdown",
    url="https://github.com/yourusername/api-validator",
    packages=find_packages(),
    classifiers=[
        "Development Status :: 3 - Alpha",
        "Intended Audience :: Developers",
        "License :: OSI Approved :: MIT License",
        "Operating System :: OS Independent",
        "Programming Language :: Python :: 3",
        "Programming Language :: Python :: 3.7",
        "Programming Language :: Python :: 3.8",
        "Programming Language :: Python :: 3.9",
        "Programming Language :: Python :: 3.10",
        "Programming Language :: Python :: 3.11",
        "Topic :: Software Development :: Libraries :: Python Modules",
        "Topic :: Software Development :: Quality Assurance",
        "Topic :: Internet :: WWW/HTTP :: HTTP Servers",
    ],
    python_requires=">=3.7",
    install_requires=requirements,
    entry_points={
        'console_scripts': [
            'api-validator = api_validator.cli:main',
        ],
    },
    keywords=[
        'api', 'validation', 'testing', 'contract', 'openapi', 
        'swagger', 'fastapi', 'flask', 'django', 'ci/cd'
    ],
    project_urls={
        'Documentation': 'https://github.com/yourusername/api-validator/blob/main/README.md',
        'Source': 'https://github.com/yourusername/api-validator',
        'Tracker': 'https://github.com/yourusername/api-validator/issues',
    },
)
EOF

# Create requirements.txt
cat > requirements.txt << 'EOF'
requests>=2.25.1
EOF

# Create README.md
cat > README.md << 'EOF'
# API Validation Library

A Python library for discovering, documenting, and validating REST APIs to prevent breaking changes in enterprise environments.

## 🚀 Features

- **API Discovery**: Automatically discover API endpoints and generate OpenAPI specifications from live APIs
- **Contract Validation**: Validate live APIs against their specifications to catch breaking changes
- **CI/CD Integration**: Easy integration with deployment pipelines to prevent breaking changes
- **Framework Support**: Integrations for FastAPI, Flask, and Django
- **Database Storage**: SQLite-based storage for specifications and validation results
- **Command Line Interface**: Easy-to-use CLI for validation tasks

## 📦 Installation

```bash
pip install -e .