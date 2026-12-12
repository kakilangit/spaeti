# Disk cleaner for self-hosted runner hosts: Linux (systemd timers) and macOS (the runner user's crontab).
# Copy this folder to the host and run it there, as the admin user.
#   make dry-run      show what would be removed, change nothing
#   make install      put the script in place and the schedule: daily 03:15 plus every 30 min when the disk is at 85% or more
#   make status       the schedule and the last log lines
#   make uninstall
# Linux: /usr/local/sbin/runner-cleanup.sh, units runner-cleanup.timer (daily) and runner-cleanup-lowdisk.timer (every 30 min), log /var/log/runner-cleanup.log.
# macOS: ~/runner-kit/runner-cleanup.sh, two lines in the crontab of the user who owns ~/actions-runner-*, log ~/runner-cleanup.log.

OS := $(shell uname -s)
SCRIPT := $(CURDIR)/runner-cleanup.sh
MARK := \# runner-cleanup (managed by make install)

ifeq ($(OS),Darwin)
DEST := $(HOME)/runner-kit/runner-cleanup.sh
LOGF := $(HOME)/runner-cleanup.log
else
DEST := /usr/local/sbin/runner-cleanup.sh
LOGF := /var/log/runner-cleanup.log
endif

.PHONY: dry-run install uninstall status
dry-run:
	@sudo_or_not=$$([ "$(OS)" = Linux ] && echo "sudo" || true); $$sudo_or_not sh $(SCRIPT) --dry-run

ifeq ($(OS),Darwin)
install:
	mkdir -p $(HOME)/runner-kit && install -m 755 $(SCRIPT) $(DEST)
	( crontab -l 2>/dev/null | grep -v 'runner-cleanup' ; \
	  echo "15 3 * * * CLEAN_LOG=$(LOGF) $(DEST)  $(MARK)" ; \
	  echo "*/30 * * * * RUN_IF_PCT=85 CLEAN_LOG=$(LOGF) $(DEST)  $(MARK)" ) | crontab -
	@crontab -l | grep runner-cleanup
uninstall:
	crontab -l 2>/dev/null | grep -v 'runner-cleanup' | crontab - ; rm -f $(DEST)
status:
	@crontab -l 2>/dev/null | grep runner-cleanup || echo "not scheduled"; tail -n 15 $(LOGF) 2>/dev/null
else
UNITS := /etc/systemd/system
install:
	sudo install -m 755 $(SCRIPT) $(DEST)
	printf '%s\n' '[Unit]' 'Description=Runner disk cleanup (daily)' '[Service]' 'Type=oneshot' 'Nice=10' 'IOSchedulingClass=idle' \
	  'Environment=CLEAN_LOG=$(LOGF)' 'ExecStart=$(DEST)' | sudo tee $(UNITS)/runner-cleanup.service >/dev/null
	printf '%s\n' '[Unit]' 'Description=Runner disk cleanup (only when the disk is at 85% or more)' '[Service]' 'Type=oneshot' 'Nice=10' 'IOSchedulingClass=idle' \
	  'Environment=CLEAN_LOG=$(LOGF) RUN_IF_PCT=85' 'ExecStart=$(DEST)' | sudo tee $(UNITS)/runner-cleanup-lowdisk.service >/dev/null
	printf '%s\n' '[Unit]' 'Description=Runner disk cleanup, daily' '[Timer]' 'OnCalendar=*-*-* 03:15:00' 'Persistent=true' \
	  '[Install]' 'WantedBy=timers.target' | sudo tee $(UNITS)/runner-cleanup.timer >/dev/null
	printf '%s\n' '[Unit]' 'Description=Runner disk cleanup, every 30 min if the disk is filling' '[Timer]' 'OnCalendar=*:00,30:00' \
	  '[Install]' 'WantedBy=timers.target' | sudo tee $(UNITS)/runner-cleanup-lowdisk.timer >/dev/null
	sudo rm -f /etc/cron.d/runner-cleanup
	sudo systemctl daemon-reload
	sudo systemctl enable --now runner-cleanup.timer runner-cleanup-lowdisk.timer
	@systemctl list-timers 'runner-cleanup*' --no-pager
uninstall:
	-sudo systemctl disable --now runner-cleanup.timer runner-cleanup-lowdisk.timer
	sudo rm -f $(UNITS)/runner-cleanup.service $(UNITS)/runner-cleanup-lowdisk.service $(UNITS)/runner-cleanup.timer $(UNITS)/runner-cleanup-lowdisk.timer $(DEST)
	sudo systemctl daemon-reload
status:
	@systemctl list-timers 'runner-cleanup*' --no-pager; tail -n 15 $(LOGF) 2>/dev/null
endif
