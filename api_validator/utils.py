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
