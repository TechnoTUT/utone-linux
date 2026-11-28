# Show the IP addresses at login (as on the Debian based utone-linux).
if [ -n "$PS1" ]; then
    echo
    echo "IP Addresses:"
    ip -br addr | awk '$1 != "lo" && $3 != "" {print "  " $1 ": " $3}'
    echo
fi
