from setuptools import setup, find_packages

with open("README.md", "r", encoding="utf-8") as fh:
    long_description = fh.read()

with open("requirements.txt", "r", encoding="utf-8") as fh:
    requirements = [line.strip() for line in fh if line.strip() and not line.startswith("#")]

setup(
    name="api-validator",
    version="0.1.0",
    author="Adithya Guru sai",
    author_email="adithyakukkapalli@gmail.com",
    description="A library for discovering, documenting, and validating REST APIs to prevent breaking changes",
    long_description=long_description,
    long_description_content_type="text/markdown",
    url="https://github.com/adithyagurusai/api-validator",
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
        'Documentation': 'https://github.com/adithyagurusai/api-validator/blob/main/README.md',
        'Source': 'https://github.com/adithyagurusai/api-validator',
        'Tracker': 'https://github.com/adithyagurusai/api-validator/issues',
    },
)
