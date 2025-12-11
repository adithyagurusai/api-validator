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
