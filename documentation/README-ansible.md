# Ansible Language Server

To be able to use the ansible-language server, you need to build and install it first.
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

