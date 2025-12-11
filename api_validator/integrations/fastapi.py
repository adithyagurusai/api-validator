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
