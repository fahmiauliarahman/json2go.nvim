.PHONY: test test-utils test-converter lint clean

PLENARY_DIR ?= /tmp/plenary.nvim

test: $(PLENARY_DIR)
	nvim --headless -u tests/minimal_init.lua -c "PlenaryBustedDirectory tests/ {minimal_init = 'tests/minimal_init.lua'}"

test-utils: $(PLENARY_DIR)
	nvim --headless -u tests/minimal_init.lua -c "PlenaryBustedFile tests/utils_spec.lua"

test-converter: $(PLENARY_DIR)
	nvim --headless -u tests/minimal_init.lua -c "PlenaryBustedFile tests/converter_spec.lua"

$(PLENARY_DIR):
	git clone --depth 1 https://github.com/nvim-lua/plenary.nvim $(PLENARY_DIR)

lint:
	@echo "Checking Lua syntax..."
	@for f in lua/json2go/*.lua plugin/*.lua; do \
		nvim --headless -u NONE -c "lua local f = loadfile('$$f'); if f then print('OK: $$f') else print('ERROR: $$f'); os.exit(1) end" -c "q"; \
	done

clean:
	rm -rf $(PLENARY_DIR)
