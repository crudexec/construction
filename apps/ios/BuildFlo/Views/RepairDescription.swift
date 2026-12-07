import SwiftUI
import WebKit

/// Edits the same restricted text tree used by the work order API. The local
/// document has no base URL, network access, navigation or session credentials.
struct RepairDescription: UIViewRepresentable {
    let initial: [RepairNode]
    var editable = true
    var changed: ([RepairNode]) -> Void = { _ in }

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        let parent: RepairDescription
        init(_ parent: RepairDescription) { self.parent = parent }
        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.frameInfo.isMainFrame, JSONSerialization.isValidJSONObject(message.body),
                  let data = try? JSONSerialization.data(withJSONObject: message.body),
                  let nodes = try? JSONDecoder().decode([RepairNode].self, from: data) else { return }
            parent.changed(nodes)
        }
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            decisionHandler(action.request.url?.absoluteString == "about:blank" ? .allow : .cancel)
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    static func dismantleUIView(_ view: WKWebView, coordinator: Coordinator) { view.configuration.userContentController.removeScriptMessageHandler(forName: "changed") }
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.userContentController.add(context.coordinator, name: "changed")
        let view = WKWebView(frame: .zero, configuration: config)
        view.navigationDelegate = context.coordinator
        let data = (try? JSONEncoder().encode(initial)) ?? Data("[]".utf8)
        let html = """
        <!doctype html><meta name="viewport" content="width=device-width,initial-scale=1">
        <meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; form-action 'none'">
        <style>:root{color-scheme:light dark}body{font:-apple-system-body;margin:8px}nav{position:sticky;top:0;background:Canvas;display:flex;flex-wrap:wrap;gap:3px}button{min-height:38px;min-width:35px;color:LinkText;font-size:17px}#editor{min-height:130px;padding:8px 2px;white-space:pre-wrap;outline:none}blockquote{margin-inline:1.4em}</style>
        <nav id="tools"></nav><div id="editor" role="textbox" aria-label="Work order description" contenteditable="\(editable)"></div>
        <script>
        const tags=new Set(['p','div','br','strong','em','u','ul','ol','li','blockquote']);
        function render(n){if(typeof n==='string')return document.createTextNode(n);
          const el=document.createElement(tags.has(n.tag)?n.tag:'div');el.append(...n.children.map(render));return el}
        const bytes=Uint8Array.from(atob('\(data.base64EncodedString())'),c=>c.charCodeAt(0));
        editor.append(...JSON.parse(new TextDecoder().decode(bytes)).map(render));
        function read(n){if(n.nodeType===3)return [n.textContent];if(n.nodeType!==1)return [];
          let tag=n.tagName.toLowerCase(),children=[...n.childNodes].flatMap(read);
          if(tag==='b')tag='strong';if(tag==='i')tag='em';
          if(n.style.fontWeight==='bold'||+n.style.fontWeight>=600)children=[{tag:'strong',children}];
          if(n.style.fontStyle==='italic')children=[{tag:'em',children}];
          if(n.style.textDecoration.includes('underline')||n.style.textDecorationLine.includes('underline'))children=[{tag:'u',children}];
          return tags.has(tag)?[{tag,children}]:children}
        const report=()=>window.webkit.messageHandlers.changed.postMessage([...editor.childNodes].flatMap(read));
        if(editor.isContentEditable){
          for(const [command,label,title] of [['bold','𝐁','Bold'],['italic','𝑖','Italic'],['underline','U̲','Underline'],['insertUnorderedList','•','Bullet list'],['insertOrderedList','1.','Numbered list'],['indent','→','Indent'],['outdent','←','Outdent']]){
            const button=document.createElement('button');button.textContent=label;button.setAttribute('aria-label',title);
            button.onmousedown=e=>e.preventDefault();button.onclick=()=>{editor.focus();document.execCommand(command);report()};tools.append(button)}
          editor.oninput=report;editor.onpaste=e=>{e.preventDefault();document.execCommand('insertText',false,e.clipboardData.getData('text/plain'))};
          editor.ondrop=e=>e.preventDefault();
          editor.onkeydown=e=>{if(e.key==='Tab'){e.preventDefault();document.execCommand(e.shiftKey?'outdent':'indent');report()}};
        }
        </script>
        """
        view.loadHTMLString(html, baseURL: nil)
        return view
    }
    func updateUIView(_ view: WKWebView, context: Context) {}
}

