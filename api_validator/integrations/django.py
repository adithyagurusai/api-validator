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
