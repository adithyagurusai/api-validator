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
