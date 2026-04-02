PREFIX ?= $(HOME)/.local
DATA_DIR = $(PREFIX)/share/zte
BIN_DIR = $(PREFIX)/bin
BASH_COMP_DIR = $(PREFIX)/share/bash-completion/completions
ZSH_COMP_DIR = $(PREFIX)/share/zsh/site-functions

install:
	mkdir -p $(BIN_DIR)
	install -Dm 755 src/zte.sh $(DATA_DIR)/zte.sh
	install -Dm 755 src/reboot.sh $(DATA_DIR)/reboot.sh
	ln -sf $(abspath $(DATA_DIR)/zte.sh) $(BIN_DIR)/zte
	install -Dm 644 completions/bash/zte $(BASH_COMP_DIR)/zte
	install -Dm 644 completions/zsh/_zte $(ZSH_COMP_DIR)/_zte

uninstall:
	rm -f $(BIN_DIR)/zte
	rm -f $(BASH_COMP_DIR)/zte
	rm -f $(ZSH_COMP_DIR)/_zte
	rm -rf $(DATA_DIR)

.PHONY: install uninstall
