const fields = JSON.parse(process.argv[2]);
const expressions = JSON.parse(process.argv[3]);

const all = fields.map((field) => ({
  tagName: "INPUT", type: "text", disabled: false, readOnly: false, form: null, labels: [], shadowRoot: null,
  maxLength: -1, tabIndex: 0, name: "", id: field.id, attributes: { autocomplete: field.autocomplete },
  getAttribute(name) { return name in this.attributes ? this.attributes[name] : null; },
  setAttribute(name, value) { this.attributes[name] = String(value); },
  removeAttribute(name) { delete this.attributes[name]; },
  getClientRects() { return [{}]; },
  getBoundingClientRect() { return { width: 200, height: 30 }; },
}));

globalThis.location = { origin: "https://checkout.pci.shopifyinc.com" };
globalThis.getComputedStyle = () => ({ display: "block", visibility: "visible" });
globalThis.document = {
  querySelector(selector) { return this.querySelectorAll(selector)[0] || null; },
  querySelectorAll(selector) {
    const [, name, value] = selector.match(/^\[([^=\]]+)(?:="(.*)")?\]$/) || [];
    return selector === "*" ? all : all.filter((el) => name in el.attributes && (value === undefined || el.attributes[name] === value));
  },
};

console.log(JSON.stringify(expressions.map((expression) => (0, eval)(expression))));
