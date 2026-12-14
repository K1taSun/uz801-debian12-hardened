# uz801-pierwsze-logowanie.sh (profile.d): powitanie przy pierwszym logowaniu (UZ801).
# Zmiane hasla domyslnego wymusza wczesniej PAM (haslo wygasle). Tutaj: informacje
# i propozycja klucza SSH, jednorazowo (znacznik ~/.uz801-powitanie).
if [ -n "${PS1:-}" ] && [ -t 0 ] && [ -f "$HOME/.uz801-powitanie" ]; then
    rm -f "$HOME/.uz801-powitanie"
    echo
    echo "=== UZ801: pierwsze logowanie ==="
    echo "Haslo zostalo zmienione - uzywaj go do logowania i do sudo."
    [ -r "$HOME/hotspot-haslo.txt" ] && { echo; cat "$HOME/hotspot-haslo.txt"; }
    echo
    if [ ! -s "$HOME/.ssh/authorized_keys" ]; then
        uz801-klucz || true
    else
        echo "Klucz SSH jest juz dodany. Kolejny klucz: uz801-klucz"
    fi
    echo
    echo "Stan systemu: sudo verify-hardening"
    echo
fi
