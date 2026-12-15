;;; post-init-theme.el --- Look and Feel -*- lexical-binding: t; -*-
;;;
;;; LV-Emacs --- Theme, Fonts, and Icons
;;;
;;; Commentary:
;; Configures typography, Modus/Ef themes, nerd-icons integration, and
;; minor-mode lighter cleanup.

;;; Code:

;; --- Forward declarations
(declare-function modus-themes-load-theme "modus-themes" (theme))

;; --- Typography & Fonts ---
(use-package emacs
  :ensure nil
  :config
  ;; Set default, variable-pitch, fixed-pitch, and symbol fonts
  (set-face-attribute 'default nil :family "JuliaMono" :height 120)
  (set-face-attribute 'variable-pitch nil :family "Inter")
  (set-face-attribute 'fixed-pitch nil :family "JuliaMono")
  (set-fontset-font t 'symbol (font-spec :family "JuliaMono")))

;; Use variable-pitch fonts for prose in text modes while keeping code/tables monospace
(defun lv/disable-mixed-pitch ()
  "Disable `mixed-pitch-mode' to keep JuliaMono monospace font."
  (when (bound-and-true-p mixed-pitch-mode)
    (mixed-pitch-mode -1)))

(use-package mixed-pitch
  :ensure t
  :hook 
  (text-mode . mixed-pitch-mode)
  ((yaml-mode yaml-ts-mode lv-ansible-mode) . lv/disable-mixed-pitch))

;; --- Theme Configuration (Ef Themes via Modus Themes) ---
 (use-package ef-themes
  :ensure t
  :functions
  (ef-themes-take-over-modus-themes-mode)
  :init
  ;; Allow ef-themes to integrate directly with modus-themes commands and settings
  (ef-themes-take-over-modus-themes-mode 1)
  ;; Configure Modus/Ef theme appearance options before loading the theme
  (setq modus-themes-mixed-fonts t
        modus-themes-italic-constructs t
        modus-themes-bold-constructs t
        modus-themes-variable-pitch-ui t
        modus-themes-headings '((1 1.5)
                                (2 1.17)))
  :config
  ;; Load the preferred dark Ef theme
  (modus-themes-load-theme 'ef-bio))

(load-theme 'ef-bio t)
;; --- Icons & UI Polish ---
(defun lv-emacs--safe-nerd-icon (orig &rest args)
  "Call ORIG with ARGS, returning an empty string on rendering errors."
  (condition-case nil
      (apply orig args)
    (error "")))

(use-package nerd-icons
  :ensure t
  :config
  ;; Guard icon helper functions against missing glyph errors during rendering
  (dolist (fn '(nerd-icons-octicon
                nerd-icons-faicon
                nerd-icons-codicon
                nerd-icons-mdicon
                nerd-icons-devicon
                nerd-icons-sucicon
                nerd-icons-flicon
                nerd-icons-wicon
                nerd-icons-pomicon
                nerd-icons-ipsicon))
    (when (fboundp fn)
      (advice-add fn :around #'lv-emacs--safe-nerd-icon))))

(use-package nerd-icons-completion
  :ensure t
  :after nerd-icons
  :functions 
  (nerd-icons-completion-mode
   nerd-icons-completion-marginalia-setup)
  :init
  ;; Integrate nerd-icons with Marginalia completion annotations
  (add-hook 'marginalia-mode-hook #'nerd-icons-completion-marginalia-setup)
  :config
  (nerd-icons-completion-mode 1))

(use-package nerd-icons-dired
  :ensure t
  :after nerd-icons
  :hook (dired-mode . nerd-icons-dired-mode))

(use-package nerd-icons-ibuffer
  :ensure t
  :after nerd-icons
  :hook (ibuffer-mode . nerd-icons-ibuffer-mode))

;; --- Mode-line Lighter Cleanup ---
(use-package diminish
  :ensure t
  :defer t)

(provide 'post-init-theme)
;;; post-init-theme.el ends here
