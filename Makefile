IMAGE  ?= ubuntu-24.04
LAYOUT ?= plain

.PHONY: init validate build clean

init:
	packer init packer

validate: init
	packer validate -var-file=images/$(IMAGE).pkrvars.hcl -var layout=$(LAYOUT) \
	  -var build_password=validate packer

# The build password lives only for the build: generated here, never stored.
build: init
	packer build -var-file=images/$(IMAGE).pkrvars.hcl -var layout=$(LAYOUT) \
	  -var build_password="$$(openssl rand -hex 16)" packer

clean:
	rm -rf output dist
