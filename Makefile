# Installs the game for the love command (LÖVE 11.5). There is nothing to build.
PREFIX ?= /usr/local
ID = io.github.mandarancio.Orbital-Ballistics
DATA = $(PREFIX)/share/orbital-ballistics
D = $(DESTDIR)$(PREFIX)

.PHONY: all run install love

all:

run:
	./run.sh

install:
	install -d "$(DESTDIR)$(DATA)/assets" "$(D)/bin"
	install -m644 src/*.lua "$(DESTDIR)$(DATA)"
	install -m644 src/assets/* "$(DESTDIR)$(DATA)/assets"
	sed 's|@DATADIR@|$(DATA)|' dist/orbital-ballistics.in > "$(D)/bin/orbital-ballistics"
	chmod 755 "$(D)/bin/orbital-ballistics"
	install -Dm644 dist/$(ID).desktop -t "$(D)/share/applications"
	install -Dm644 dist/$(ID).metainfo.xml -t "$(D)/share/metainfo"
	install -Dm644 dist/$(ID).svg -t "$(D)/share/icons/hicolor/scalable/apps"
	install -Dm644 LICENSE dist/LICENSE.whitrabt.txt -t "$(D)/share/licenses/$(ID)"

# a single file to play with LÖVE on any system
love:
	rm -f orbital-ballistics.love
	cd src && zip -q9 ../orbital-ballistics.love *.lua assets/*
	zip -q9j orbital-ballistics.love LICENSE dist/LICENSE.whitrabt.txt
