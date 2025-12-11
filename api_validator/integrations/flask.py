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
