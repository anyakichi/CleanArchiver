#
# Makefile:
# 	Make CleanArchiver application
#

#XFLAGS=		-activeconfiguration

.PHONY: build test installsrc install clean

build:
	xcodebuild ${XFLAGS}

test:
	xcodebuild ${XFLAGS} -scheme CleanArchiver test

installsrc:
	xcodebuild ${XFLAGS} installsrc

install:
	xcodebuild ${XFLAGS} install

clean:
	xcodebuild ${XFLAGS} clean
