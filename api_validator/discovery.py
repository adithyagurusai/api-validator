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
