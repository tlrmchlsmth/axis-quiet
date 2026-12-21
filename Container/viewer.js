import RFB from '@novnc/novnc';

const post = message => window.webkit.messageHandlers.axis.postMessage(message);
const channel = {
    readyState: 'open', protocol: '', binaryType: 'arraybuffer',
    onerror: null, onmessage: null, onopen: null,
    send(bytes) {
        for (let offset = 0; offset < bytes.length; offset += 8192) {
            post(btoa(String.fromCharCode(...bytes.subarray(offset, offset + 8192))));
        }
    },
    close() { this.readyState = 'closed'; post(':closed'); }
};
const rfb = new RFB(document.getElementById('desktop'), channel);
rfb.qualityLevel = 9;
rfb.scaleViewport = true;
rfb.addEventListener('connect', () => { rfb.focus(); post(':connected'); });
rfb.addEventListener('disconnect', () => post(':closed'));
window.receive = data => {
    const bytes = Uint8Array.from(atob(data), c => c.charCodeAt(0));
    channel.onmessage({data: bytes.buffer});
};

// Move the full noVNC surface behind a clipped viewport. noVNC uses the
// canvas bounding rect for input, so mouse coordinates retain the offset.
const desktop = document.getElementById('desktop');
let crop;
function layout() {
    if (!crop) {
        desktop.style.cssText = '';
        return;
    }
    const [x, y, width, height, screenWidth, screenHeight] = crop;
    const scale = Math.min(innerWidth / width, innerHeight / height);
    Object.assign(desktop.style, {
        position: 'absolute',
        width: Math.ceil(screenWidth * scale) + 'px',
        height: Math.ceil(screenHeight * scale) + 'px',
        left: -x * scale + 'px',
        top: -y * scale + 'px',
    });
}
window.setCrop = bounds => {
    crop = bounds;
    layout();
    // Sync input scaling even when WebKit throttles resize callbacks.
    rfb.scaleViewport = true;
};
window.addEventListener('resize', layout);
post(':ready');
