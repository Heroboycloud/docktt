# syntax=docker/dockerfile:1
# Lightweight VNC desktop — Debian slim + TigerVNC + XFCE minimal
# Build: docker build -t light-vnc .
# Run:   docker run -d --name light-vnc -p 5901:5901 -e VNC_PASSWORD=secret12 light-vnc
# Connect with any VNC viewer to localhost:5901

FROM debian:bookworm-slim

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    DISPLAY=:1 \
    VNC_RESOLUTION=1280x800 \
    VNC_DEPTH=24

# Single apt transaction, minimal package set, no recommends
RUN apt-get update && apt-get install -y --no-install-recommends \
      tigervnc-standalone-server \
      tigervnc-common \
      xfce4-session \
      xfwm4 \
      xfdesktop4 \
      xfce4-panel \
      xfce4-settings \
      xfce4-terminal \
      dbus-x11 \
      x11-xserver-utils \
      xauth \
      fonts-dejavu-core \
      sudo \
 && apt-get clean && rm -rf /var/lib/apt/lists/* /tmp/*

# Non-root user (uid 1000)
RUN useradd -m -s /bin/bash -u 1000 desk \
 && echo "desk ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/desk \
 && chmod 0440 /etc/sudoers.d/desk

# VNC startup: disable compositing for lower CPU, start XFCE via dbus
COPY --chmod=755 <<'EOF' /usr/local/bin/start-vnc.sh
#!/bin/bash
set -e

RES="${VNC_RESOLUTION:-1280x800}"
DEPTH="${VNC_DEPTH:-24}"

# Generate or use provided password
if [ -z "$VNC_PASSWORD" ]; then
  VNC_PASSWORD=$(tr -dc 'A-Za-z0-9' </dev/urandom | head -c 8)
  echo "[!] Generated VNC password: ${VNC_PASSWORD}"
fi
mkdir -p "$HOME/.vnc"
echo "$VNC_PASSWORD" | vncpasswd -f > "$HOME/.vnc/passwd"
chmod 600 "$HOME/.vnc/passwd"

# Clean stale locks
rm -f /tmp/.X1-lock /tmp/.X11-unix/X1

# Minimal xstartup — no compositor, no session manager
cat > "$HOME/.vnc/xstartup" <<'XEOF'
#!/bin/sh
unset SESSION_MANAGER
unset DBUS_SESSION_BUS_ADDRESS
export XDG_CURRENT_DESKTOP=XFCE
exec dbus-launch --exit-with-session startxfce4
XEOF
chmod +x "$HOME/.vnc/xstartup"

echo "[+] VNC ready on :5901 (${RES}, depth ${DEPTH})"
exec vncserver :1 -fg -geometry "$RES" -depth "$DEPTH" \
     -localhost no -SecurityTypes VncAuth -rfbport 5901
EOF

USER desk
WORKDIR /home/desk
EXPOSE 5901
ENTRYPOINT ["/usr/local/bin/start-vnc.sh"]
