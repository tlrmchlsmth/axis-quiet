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
rfb.scaleViewport = true;
rfb.addEventListener('connect', () => { rfb.focus(); post(':connected'); });
rfb.addEventListener('disconnect', () => post(':closed'));
window.receive = data => {
    const bytes = Uint8Array.from(atob(data), c => c.charCodeAt(0));
    channel.onmessage({data: bytes.buffer});
};
post(':ready');
