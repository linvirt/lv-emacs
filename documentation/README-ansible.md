# Ansible Language Server

To be able to use the ansible-language server, you need to build and install it first.
You can find it on [Aur](https://aur.archlinux.org/packages/ansible-language-server) if you are an Arch user,
otherwise, you can compile it from source. 

First, ensure that nodejs and pnpm are installed, then execute the following commands:


```
git clone https://github.com/ansible/vscode-ansible.git

cd vscode-ansible

git checkout next

pnpm install --frozen-lockfile

pnpm run build
```

You can ignore warnings during this process.

Next, copy the result:

```
mkdir -p ~/.local/lib/ansible-language-server/
cp -r dist/* ~/.local/lib/ansible-language-server/
```

Do not forget to edit `post-init-complete.el` to adjust the path to the language server, like:

```
(defvar lv-ansible-language-server-script
  (expand-file-name
   "~/.local/lib/ansible-language-server/server.js"
  "Path to the Ansible language server entry script.")
```
