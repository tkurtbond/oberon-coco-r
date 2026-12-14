# Build Coco/R with poc, the Peaseblossom Oberon compiler:
#
#   make          build build/coco
#   make test     check that coco regenerates its own scanner and parser
#                 (CRS.Mod, CRP.Mod from CR.ATG) unchanged, and that the
#                 example in examples/calc generates, compiles and runs
#   make clean
#
# poc writes its .sym, .ll and .o files beside the sources it compiles, so
# it runs in build/, where the sources are symlinked.

POC ?= poc
BUILDDIR = build
MODULES = Sets CRS CRT CRA CRX CRP CRF Coco
SOURCES = $(addprefix src/,$(addsuffix .Mod,$(MODULES)))

.PHONY: all test clean

all: $(BUILDDIR)/coco

$(BUILDDIR)/coco: $(SOURCES)
	mkdir -p $(BUILDDIR)
	cd $(BUILDDIR) && for m in $(MODULES); do ln -sf ../src/$$m.Mod .; done
	cd $(BUILDDIR) && $(POC) -o coco Coco.Mod

test: $(BUILDDIR)/coco
	rm -rf $(BUILDDIR)/boot $(BUILDDIR)/calc
	mkdir -p $(BUILDDIR)/boot $(BUILDDIR)/calc
	$(BUILDDIR)/coco -o $(BUILDDIR)/boot src/CR.ATG
	cmp src/CRS.Mod $(BUILDDIR)/boot/CRS.Mod
	cmp src/CRP.Mod $(BUILDDIR)/boot/CRP.Mod
	cp examples/calc/Calc.ATG examples/calc/CalcMain.Mod $(BUILDDIR)/calc/
	ln -sf ../../src/CRF.Mod $(BUILDDIR)/calc/
	cd $(BUILDDIR)/calc && ../coco -frames ../../src Calc.ATG
	cd $(BUILDDIR)/calc && $(POC) -o calcmain CalcMain.Mod
	$(BUILDDIR)/calc/calcmain examples/calc/in.txt | diff examples/calc/expected.txt -
	@echo "all tests passed"

clean:
	rm -rf $(BUILDDIR)
