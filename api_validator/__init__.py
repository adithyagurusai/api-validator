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
