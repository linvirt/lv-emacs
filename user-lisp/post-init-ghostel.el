;;; post-init-ghostel.el --- Terminal Emulator -*- lexical-binding: t; -*-
;;;
;;; LV-Emacs --- Ghostel Terminal Integration
;;;
;;; Commentary:
;; Configuration for the Ghostel terminal emulator, including keybindings,
;; Magit eval commands, project.el integration, compile/shell/comint hooks,
;; and Org mode integration.

;;; Code:

;; Forward declaration for the lazily loaded Ghostel package.
(declare-function ghostel-send-key "ghostel"
                  (key &optional modifiers))

;; --- Helper Commands ---
(defun my/ghostel-send-C-k-and-kill ()
  "Send `C-k' to Ghostel while copying from point to end of line to kill-ring."
  (interactive)
  (kill-ring-save (point) (line-end-position))
  (ghostel-send-key "k" "ctrl"))

(defun my/ghostel-send-ctrl-p ()
  "Send `C-p' to the Ghostel terminal process."
  (interactive)
  (ghostel-send-key "p" "ctrl"))

(defun my/ghostel-send-ctrl-n ()
  "Send `C-n' to the Ghostel terminal process."
  (interactive)
  (ghostel-send-key "n" "ctrl"))

;; --- Core Ghostel Configuration ---
(use-package ghostel
  :ensure t
  :hook ((after-init . ghostel-status-indicator-mode)
         (ghostel-mode . (lambda ()
                           (display-line-numbers-mode -1))))
  :bind (("C-x m" . ghostel)
         :map ghostel-semi-char-mode-map
         ("C-s" . consult-line)
         ("C-k" . my/ghostel-send-C-k-and-kill)
         ("M-p" . my/ghostel-send-ctrl-p)
         ("M-n" . my/ghostel-send-ctrl-n))
  :config
  ;; Allow Ghostel to invoke Magit status in the current buffer when requested
  (add-to-list 'ghostel-eval-cmds
               '("magit-status-setup-buffer" magit-status-setup-buffer)))

;; --- Project.el Integration ---
(use-package ghostel-project
  :after project
  :bind (:map project-prefix-map
              ("m" . ghostel-project)
              ("M" . ghostel-project-list-buffers))
  :config
  (add-to-list 'project-switch-commands
               '(ghostel-project "Ghostel") t)
  (add-to-list 'project-switch-commands
               '(ghostel-project-list-buffers "Ghostel buffers") t)
  ;; Ensure `project-kill-buffers' (C-x p k) also cleans up project terminals
  (add-to-list 'project-kill-buffer-conditions
               '(derived-mode . ghostel-mode)))

;; --- Compilation, Shell, Comint & Org Integrations ---
(use-package ghostel-compile
  :hook (after-init . ghostel-compile-global-mode))

(use-package ghostel-shell-command
  :hook (after-init . ghostel-shell-command-global-mode))

(use-package ghostel-comint
  :hook (after-init . ghostel-comint-global-mode))

(use-package ghostel-org
  :after org)

(provide 'post-init-ghostel)
;;; post-init-ghostel.el ends here
