const {test, beforeEach, afterEach, mock} = require('node:test');
const assert = require('node:assert/strict');
const {EventEmitter} = require('node:events');
process.env.FUNCTIONS_EMULATOR = 'true';
process.env.GEMINI_API_KEY = 'unit-test-placeholder';
const {analyzeBusiness} = require('../lib/index.js');
const {getAuth} = require('firebase-admin/auth');
let calls, handleFetch;
const model = (parts, finishReason = 'STOP') => Response.json({candidates: [{finishReason, content: {role: 'model', parts}}]});
beforeEach(() => {
  process.env.FUNCTIONS_EMULATOR = 'true';
  delete process.env.RENDER;
  process.env.GEMINI_API_KEY = 'unit-test-placeholder';
  calls = [];
  handleFetch = async () => model([{text: 'Hello. Ask about your business.'}]);
  mock.method(getAuth(), 'verifyIdToken', async token => {
    if (token !== 'unit-test-token') throw new Error('invalid token');
    return {uid: 'test-user'};
  });
  mock.method(globalThis, 'fetch', async (url, options) => {
    calls.push({url: String(url), options});
    return handleFetch(String(url), options);
  });
});
afterEach(() => {
  delete process.env.RENDER;
  mock.restoreAll();
});
async function request({method = 'POST', token = 'unit-test-token', body = {message: 'How is the business doing?'}} = {}) {
  const req = {method, headers: {origin: 'http://localhost:8080'}, body,
    get: name => name === 'authorization' && token ? `Bearer ${token}` : undefined};
  req.header = req.get;
  const res = Object.assign(new EventEmitter(), {code: 200, headers: {},
    getHeader(name) {return this.headers[name];}, setHeader(name, value) {this.headers[name] = value;},
    set(name, value) {this.headers[name] = value; return this;}, status(code) {this.code = code; return this;},
    end() {this.emit('finish');}, json(body) {this.body = body; this.emit('finish'); return this;}});
  await analyzeBusiness(req, res);
  return res;
}

test('TC-AI-01: Prompt includes system prompt and user question', async () => {
  const question = 'Opening hours?';

  const response = await request({body: {message: question}});
  const sent = JSON.parse(calls[0].options.body);

  assert.equal(response.code, 200);
  assert.ok(sent.systemInstruction.parts[0].text.startsWith("You are HOLLYBIZ's business assistant."));
  assert.equal(sent.contents.at(-1).parts[0].text, question);
});
