PREFIX ?= $(HOME)/.local
DATA_DIR = $(PREFIX)/share/zte
BIN_DIR = $(PREFIX)/bin
BASH_COMP_DIR = $(PREFIX)/share/bash-completion/completions
ZSH_COMP_DIR = $(PREFIX)/share/zsh/site-functions

SCRIPTS = zte.sh reboot.sh status.sh clients.sh connect.sh info.sh sms.sh

install:
	mkdir -p $(BIN_DIR)
	@for s in $(SCRIPTS); do \
		install -Dm 755 src/$$s $(DATA_DIR)/$$s; \
	done
	ln -sf $(abspath $(DATA_DIR)/zte.sh) $(BIN_DIR)/zte
	install -Dm 644 completions/bash/zte $(BASH_COMP_DIR)/zte
	install -Dm 644 completions/zsh/_zte $(ZSH_COMP_DIR)/_zte

uninstall:
	rm -f $(BIN_DIR)/zte
	rm -f $(BASH_COMP_DIR)/zte
	rm -f $(ZSH_COMP_DIR)/_zte
	rm -rf $(DATA_DIR)

.PHONY: install uninstall
