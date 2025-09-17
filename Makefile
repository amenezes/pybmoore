.DEFAULT_GOAL := about
APP_VERSION := $(shell cat pybmoore/__init__.py | grep '__version__ =' | cut -d'"' -f 2)
PYPROJECT_VERSION := $(shell head pyproject.toml | grep 'version =' | cut -d'"' -f 2)
USE_CYTHON := false

check-version:
	@echo "Verificando a versão do projeto..."
ifneq ($(APP_VERSION), $(PYPROJECT_VERSION))
	@echo "A versão do projeto não corresponde ao valor definido no arquivo pyproject.toml"
	@echo "APP_VERSION: $(APP_VERSION)"
	@echo "PYPROJECT_VERSION: $(PYPROJECT_VERSION)"
	@exit 1
endif
	@echo "OK"

lint: check-version
ifeq ($(SKIP_STYLE), )
	@echo "> applying safe automatic fixes (dev experience)..."
	uv run ruff format setup.py pybmoore tests
	uv run ruff check --fix --select F401,I,UP015,RUF010,RUF022,RUF023 setup.py pybmoore tests
endif
	@echo "> running bandit"
	uv run bandit -r -ll -ii -s B104 pybmoore
	@echo "> running radon"
	uv run radon cc -s -n B pybmoore tests
	@echo "> running complete ruff verification..."
	uv run ruff check setup.py pybmoore tests
	@echo "> running mypy..."
	uv run mypy pybmoore

tests:
	@echo "> unittest"
ifeq ($(COV), true)
	uv run python -m pytest -vv --no-cov-on-fail --color=yes --durations=10 --cov-report xml --cov-report term --cov=pybmoore tests
else
	uv run python -m pytest -vv --no-cov-on-fail --color=yes --durations=10 --cov-report term tests
endif

ci: lint tests
ifeq ($(GITHUB_HEAD_REF), false)
	@echo "> uploading coverage report..."
	uv run python -m codecov -f coverage.xml -t $$CODECOV_TOKEN
endif

build:
	@echo "> building package..."
	uv build
	@echo "OK"

build-wheels:
	@echo "> building wheels for multiple Python versions..."
	uv pip install cibuildwheel
	uv run cibuildwheel
	@echo "✓ Wheels built successfully"

build-wheel-test:
	@echo "> testing wheel build for Python 3.13..."
	uv pip install cibuildwheel
	uv run cibuildwheel --only cp313-manylinux_x86_64
	@echo "✓ Test wheel built successfully"

clean:
	@echo "> cleaning up the environment"
	@rm -rf wheelhouse/ | true
	@rm -rf build/ | true
	@rm -rf dist/ | true
	@rm -rf *.egg-info/ | true
	@rm pybmoore/_bm.c | true
	@rm pybmoore/*.so | true
	@rm pybmoore/*.html | true
ifeq ($(FORCE), true)
	@rm pybmoore/_bm.c | true
endif
	@echo "OK"

about:
	@echo "> pybmoore [$(APP_VERSION)]"
	@echo ""
	@echo "make lint         - Runs: [isort > black > flake8 > mypy]"
	@echo "make tests        - Runs: [tests]"
	@echo "make ci           - Runs: [lint > tests]"
	@echo "make clean        - Clean the environment for a new build [flag available, default FORCE=false]."
	@echo "make build        - Build package [flag available, default USE_CYTHON=false]."
	@echo "make build-wheels - Build wheels for multiple Python versions (3.10-3.13)"
	@echo "make build-wheel-test - Test wheel build for Python 3.13"
	@echo ""
	@echo "mailto: alexandre.fmenezes@gmail.com"

all: build ci

.PHONY: lint tests ci clean build build-wheels build-wheel-test all
