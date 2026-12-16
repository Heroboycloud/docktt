# syntax=docker/dockerfile:1
# Lightweight XFCE desktop (amd64) reachable with any VNC viewer, or from a
# browser through noVNC. Dark Arc theme, Papirus icons, Firefox and basic apps.
#
# Build:  docker build --platform linux/amd64 -f Dockerfile.vnc -t vnc-desktop .
# Run:    docker run --rm -it --shm-size=1g \
#             -p 127.0.0.1:5901:5901 -p 127.0.0.1:6080:6080 \
#             -e VNC_PASSWORD=secret12 vnc-desktop
# Then:   VNC viewer -> localhost:5901      or browser -> http://localhost:6080

FROM --platform=linux/amd64 debian:bookworm-slim

# Add anything you like at build time, e.g.
#   --build-arg EXTRA_PACKAGES="vlc libreoffice-writer python3"
ARG EXTRA_PACKAGES=""

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    TZ=UTC \
    USER=desk \
    HOME=/home/desk \
    DISPLAY=:1 \
    VNC_RESOLUTION=1600x900 \
    VNC_DEPTH=24

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      # --- VNC + browser access ---
      tigervnc-standalone-server tigervnc-common novnc websockify \
      # --- minimal XFCE desktop ---
      xfce4-session xfwm4 xfdesktop4 xfce4-panel xfce4-settings xfce4-notifyd \
      xfce4-appfinder thunar gvfs dbus-x11 x11-xserver-utils x11-utils xauth \
      # --- look and feel ---
      arc-theme papirus-icon-theme librsvg2-common \
      fonts-dejavu-core fonts-liberation fonts-noto-color-emoji \
      # --- apps ---
      firefox-esr xfce4-terminal mousepad ristretto xfce4-taskmanager \
      xfce4-screenshooter htop nano git curl wget ca-certificates xdg-utils \
      sudo procps \
      ${EXTRA_PACKAGES} \
 && ln -sf vnc.html /usr/share/novnc/index.html \
 && apt-get clean && rm -rf /var/lib/apt/lists/* /tmp/*

# ------------------------------------------------------------- appearance ---
COPY <<'EOF' /usr/share/backgrounds/wallpaper.svg
<svg xmlns="http://www.w3.org/2000/svg" width="1920" height="1080" viewBox="0 0 1920 1080">
  <defs>
    <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="#0f172a"/>
      <stop offset="0.55" stop-color="#1e1b4b"/>
      <stop offset="1" stop-color="#0b3b4a"/>
    </linearGradient>
    <radialGradient id="glow" cx="0.78" cy="0.2" r="0.5">
      <stop offset="0" stop-color="#38bdf8" stop-opacity="0.35"/>
      <stop offset="1" stop-color="#38bdf8" stop-opacity="0"/>
    </radialGradient>
    <radialGradient id="glow2" cx="0.15" cy="0.9" r="0.45">
      <stop offset="0" stop-color="#a78bfa" stop-opacity="0.30"/>
      <stop offset="1" stop-color="#a78bfa" stop-opacity="0"/>
    </radialGradient>
  </defs>
  <rect width="1920" height="1080" fill="url(#bg)"/>
  <rect width="1920" height="1080" fill="url(#glow)"/>
  <rect width="1920" height="1080" fill="url(#glow2)"/>
  <g fill="none" stroke="#ffffff" stroke-opacity="0.05" stroke-width="2">
    <circle cx="1500" cy="260" r="180"/>
    <circle cx="1500" cy="260" r="280"/>
    <circle cx="1500" cy="260" r="380"/>
  </g>
</svg>
EOF

COPY <<'EOF' /etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xsettings" version="1.0">
  <property name="Net" type="empty">
    <property name="ThemeName" type="string" value="Arc-Dark"/>
    <property name="IconThemeName" type="string" value="Papirus-Dark"/>
  </property>
  <property name="Gtk" type="empty">
    <property name="FontName" type="string" value="DejaVu Sans 10"/>
  </property>
  <property name="Xft" type="empty">
    <property name="Antialias" type="int" value="1"/>
    <property name="Hinting" type="int" value="1"/>
    <property name="HintStyle" type="string" value="hintslight"/>
    <property name="RGBA" type="string" value="rgb"/>
  </property>
</channel>
EOF

COPY <<'EOF' /etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfwm4.xml
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfwm4" version="1.0">
  <property name="general" type="empty">
    <property name="theme" type="string" value="Arc-Dark"/>
    <property name="use_compositing" type="bool" value="false"/>
    <property name="button_layout" type="string" value="O|HMC"/>
  </property>
</channel>
EOF

COPY <<'EOF' /etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-desktop.xml
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-desktop" version="1.0">
  <property name="backdrop" type="empty">
    <property name="screen0" type="empty">
      <property name="monitorVNC-0" type="empty">
        <property name="workspace0" type="empty">
          <property name="color-style" type="int" value="0"/>
          <property name="image-style" type="int" value="5"/>
          <property name="last-image" type="string" value="/usr/share/backgrounds/wallpaper.svg"/>
        </property>
      </property>
      <property name="monitor0" type="empty">
        <property name="workspace0" type="empty">
          <property name="color-style" type="int" value="0"/>
          <property name="image-style" type="int" value="5"/>
          <property name="last-image" type="string" value="/usr/share/backgrounds/wallpaper.svg"/>
        </property>
      </property>
    </property>
  </property>
</channel>
EOF

# ------------------------------------------------------------ VNC startup ---
COPY --chmod=755 <<'EOF' /etc/skel/.vnc/xstartup
#!/bin/sh
unset SESSION_MANAGER
unset DBUS_SESSION_BUS_ADDRESS
export XDG_CURRENT_DESKTOP=XFCE
exec dbus-launch --exit-with-session startxfce4
EOF

COPY --chmod=755 <<'EOF' /usr/local/bin/entrypoint.sh
#!/bin/bash
set -e
RES="${VNC_RESOLUTION:-1600x900}"
DEPTH="${VNC_DEPTH:-24}"

mkdir -p "$HOME/.vnc"

# Password handling (classic VNC auth only uses the first 8 characters)
if [ -z "$VNC_PASSWORD" ]; then
  VNC_PASSWORD=$(tr -dc 'A-Za-z0-9' </dev/urandom | head -c 8)
  echo "[!] VNC_PASSWORD not set -> generated one: ${VNC_PASSWORD}"
elif [ "${#VNC_PASSWORD}" -gt 8 ]; then
  echo "[!] Note: VNC only uses the first 8 characters of the password."
fi
echo "$VNC_PASSWORD" | vncpasswd -f > "$HOME/.vnc/passwd"
chmod 600 "$HOME/.vnc/passwd"

# Clean stale locks from a previous run
rm -f /tmp/.X1-lock /tmp/.X11-unix/X1

# Optional browser access (set NOVNC=0 to disable)
if [ "${NOVNC:-1}" != "0" ]; then
  websockify --web=/usr/share/novnc 6080 localhost:5901 >/tmp/novnc.log 2>&1 &
fi

echo "[+] Desktop ${RES} ready"
echo "    VNC viewer : <host>:5901"
[ "${NOVNC:-1}" != "0" ] && echo "    Browser    : http://<host>:6080"

exec vncserver :1 -fg -geometry "$RES" -depth "$DEPTH" \
     -localhost no -SecurityTypes VncAuth
EOF

# Non-root user with passwordless sudo (handy inside a throwaway desktop)
RUN useradd -m -s /bin/bash -u 1000 desk \
 && echo "desk ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/desk \
 && chmod 0440 /etc/sudoers.d/desk

USER desk
WORKDIR /home/desk
EXPOSE 5901 6080
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
