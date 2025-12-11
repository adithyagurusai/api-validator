import json
import sqlite3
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
            # Connect to database and fetch validation history
        with sqlite3.connect(self.storage.db_path) as conn:
            cursor = conn.execute(
                """
                SELECT id, result_json, passed, created_at 
                FROM validation_results 
                WHERE api_id = ? 
                ORDER BY created_at DESC 
                LIMIT ?
                """, 
                (api_id, limit)
            )
            
            history = []
            for row in cursor:
                result = {
                    'id': row[0],
                    'result': json.loads(row[1]),  # Full result dictionary
                    'passed': bool(row[2]),
                    'timestamp': row[3]
                }
                history.append(result)
        return history
    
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
        with sqlite3.connect(self.storage.db_path) as conn:
            cursor = conn.execute(
                """
                SELECT id, result_json, passed, created_at 
                FROM validation_results 
                WHERE api_id = ? 
                ORDER BY created_at DESC 
                LIMIT 1
                """, 
                (api_id,)
            )
        
            row = cursor.fetchone()
            if row:
                return ValidationResult(
                    id=row[0],
                    api_id=api_id,
                    result_json=row[1],
                    passed=bool(row[2]),
                    created_at=row[3]
                )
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
        base_url="https://jsonplaceholder.typicode.com/posts",
        # existing_spec=your_openapi_spec  # Optional
    )
    
    # Validate the API against its specification
    result = validator.validate_api(api_id)
    
    print(f"Validation passed: {result['passed']}")
    print(f"Total violations: {result['summary']['total_violations']}")
    
    return result

if __name__ == "__main__":
    example_usage()
