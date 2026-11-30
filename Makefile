.PHONY: test test-one lint format typecheck check clean

test:
	nvim -l tests/minit.lua --minitest

test-one:
	nvim -l tests/minit.lua --minitest tests/$(MODULE)_spec.lua

lint:
	stylua --check lua/ plugin/ tests/

format:
	stylua lua/ plugin/ tests/

typecheck:
	@export TMPFILE="$$(mktemp)" && \
		nvim --headless -c 'lua io.open(os.getenv("TMPFILE"),"w"):write(vim.env.VIMRUNTIME or ""):close()' -c 'q' 2>/dev/null && \
		VIMRUNTIME="$$(cat "$$TMPFILE")" && rm -f "$$TMPFILE" && \
		test -n "$$VIMRUNTIME" && \
		export VIMRUNTIME && \
		lua-language-server --check_format=pretty --check lua/ --configpath="$$(pwd)/.luarc.json" --checklevel=Warning

check: lint typecheck test

clean:
	find . -type d -name '.tests' -exec rm -rf {} +
