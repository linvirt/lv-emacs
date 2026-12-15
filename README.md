# LV-Emacs

This is my personal Emacs configuration. It's stable enough to be my daily driver.

Feel free to use this configuration:

```
git clone https://codefloe.com/linvirt/LV-Emacs.git
```

## Dependencies

Many: 

- [Julia Mono Font](https://juliamono.netlify.app)
- Ansible
- Kubectl
- Python
- Texlive
- Pandoc
- Build Essentials
  - autoconf
  - automake
  - gcc
  - patch
  - pkgconf
  - poppler-glib
- Language Servers 

And after the installation, you have to install the nerd-icons:

```
M-x nerd-icons-install-fonts
```

## Extra minor-modes

This configuration includes extra minor modes, depending on the yaml-ts-mode:

- lv-ansible-mode
- lv-ansible-doc-mode
- lv-k8s-mode

## Org-mode to Typst Exporter

Based on [ox-typst](https://github.com/jmpunkt/ox-typst), that did not work for me,
most likely caused by my org files and setup, I wrote lv-ox-typst to convert org files to typst format.

## Templates

There are some extra tempo templates available to create Kubernetes manifests,
more are coming soon.

## It is my configuration but ...

Without all the work, videos and documentation of [Protesilaos](https://protesilaos.com), and [Sacha Chua](https://sachachua.com),
i had never learned to create this configuration.

And also a lot of inspiration come from:

- [Emacs Solo](https://github.com/LionyxML/emacs-solo)
- [Emacs Prelude](https://github.com/bbatsov/prelude)
- [Chadmacs](https://github.com/Borderliner/Chadmacs)
- [minimal-emacs.d](https://github.com/jamescherti/minimal-emacs.d)

Furthermore, I suggest reading the book Mastering Emacs (https://www.masteringemacs.org) !!! 
