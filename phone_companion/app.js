import {
  disconnectFromTv,
  pollStatus,
  requestPair,
  sendOnboardingInput,
  sendRemoteCommand,
} from './plain.js';
import {
  buildBackCommand,
  buildClearTextCommand,
  buildDisconnectCommand,
  buildEditTextCommand,
  buildNavigateCommand,
  buildSeekByCommand,
  buildSelectCommand,
  buildSubmitTextCommand,
  buildTogglePlaybackCommand,
  parseInvitation,
  textEdit,
} from './commands.js';

(() => {
  'use strict';

  // Pauses that decide how the remote feels. Typing is sent after a short
  // pause so one command carries a burst of keys; a held arrow repeats about
  // six times a second, inside the TV's command budget.
  const TEXT_FLUSH_MS = 120;
  const HOLD_DELAY_MS = 420;
  const HOLD_REPEAT_MS = 160;
  const SWIPE_START_PX = 28;
  const SWIPE_STEP_PX = 56;
  const MAX_QUEUED_MOVES = 4;
  const STATUS_POLL_MS = 500;

  const $ = (id) => document.getElementById(id);
  const state = {
    invitation: null,
    sessionToken: null,
    sequence: 0,
    sending: false,
    polling: false,
    mode: 'setup',
    remoteActive: false,
    statusTimer: null,
    queue: Promise.resolve(),
    queuedMoves: 0,
    textField: 0,
    textSent: '',
    textTimer: null,
  };
  const continueRemoteButton = $('continueRemoteButton');
  const statusCard = $('statusCard');
  const statusTitle = $('statusTitle');
  const statusMessage = $('statusMessage');
  const statusIcon = $('statusIcon');
  const helpMessage = $('helpMessage');
  const pageTitle = $('pageTitle');
  const setupForm = $('setupForm');
  const formError = $('formError');
  const sendButton = $('sendButton');
  const remotePanel = $('remotePanel');
  const remoteConnection = $('remoteConnection');
  const remoteConnectionLabel = $('remoteConnectionLabel');
  const remoteFeedback = $('remoteFeedback');
  const remoteText = $('remoteText');
  const remoteTextGroup = $('remoteTextGroup');
  const keyboardButton = $('keyboardButton');
  const pad = $('pad');

  function setStatus(title, message, icon = '↔') {
    statusTitle.textContent = title;
    statusMessage.textContent = message;
    statusIcon.textContent = icon;
  }

  function readInvitation() {
    const fragment = location.hash.slice(1);
    history.replaceState(null, '', location.pathname);
    const invitation = parseInvitation(fragment);
    let endpoint;
    try {
      endpoint = new URL(invitation.endpoint);
    } catch (_) {
      throw new Error('invalid_invitation');
    }
    if (endpoint.protocol !== 'http:' || endpoint.username || endpoint.password ||
        !(isPrivateIpv4(endpoint.hostname) || endpoint.hostname.endsWith('.local'))) {
      throw new Error('invalid_invitation');
    }
    invitation.endpoint = endpoint.origin;
    state.mode = invitation.mode;
    return invitation;
  }

  function isPrivateIpv4(host) {
    const parts = host.split('.').map(Number);
    if (parts.length !== 4 || parts.some((part) => !Number.isInteger(part) || part < 0 || part > 255)) return false;
    return parts[0] === 10 ||
      (parts[0] === 172 && parts[1] >= 16 && parts[1] <= 31) ||
      (parts[0] === 192 && parts[1] === 168);
  }

  async function requestPairing() {
    // Scanning the QR is the connection: no approval step on either device.
    const response = await requestPair(state.invitation);
    if (response.phase !== 'active' || !response.sessionToken) {
      throw new Error('pairing_rejected');
    }
    state.sessionToken = response.sessionToken;
    if (state.mode === 'remote') {
      enterRemoteMode();
    } else {
      setStatus('Connected', 'Enter your Immich server and sign-in details.', '✓');
      setupForm.hidden = false;
      helpMessage.textContent = 'Keep this page open until the TV confirms.';
    }
  }

  function isTerminalPhase(phase) {
    return phase === 'expired' || phase === 'revoked' || phase === 'stopped';
  }

  // ---- Setup form -------------------------------------------------------

  function setAuthMode() {
    const method = new FormData(setupForm).get('authMethod');
    $('passwordFields').hidden = method !== 'password';
    $('apiKeyFields').hidden = method !== 'apiKey';
    $('email').required = method === 'password';
    $('password').required = method === 'password';
    $('apiKey').required = method === 'apiKey';
  }

  function clearCredentials() {
    $('password').value = '';
    $('apiKey').value = '';
    $('email').value = '';
    $('serverUrl').value = '';
  }

  async function submitSetup(event) {
    event.preventDefault();
    if (state.sending || !state.sessionToken) return;
    formError.hidden = true;
    if (!setupForm.reportValidity()) return;
    state.sending = true;
    sendButton.disabled = true;
    sendButton.textContent = 'Sending to TV…';
    const method = new FormData(setupForm).get('authMethod');
    // Spaces sneak in when a key or address is pasted; the TV trims too.
    const payload = method === 'password'
      ? { v: 1, type: 'onboardingInput', serverUrl: $('serverUrl').value.trim(), authMethod: 'password', email: $('email').value.trim(), password: $('password').value }
      : { v: 1, type: 'onboardingInput', serverUrl: $('serverUrl').value.trim(), authMethod: 'apiKey', apiKey: $('apiKey').value.replace(/\s+/g, '') };
    try {
      const response = await sendOnboardingInput(
        state.invitation,
        state.sessionToken,
        ++state.sequence,
        payload,
      );
      // Clear JS references and fields immediately after sending; never persist them.
      payload.password = '';
      payload.apiKey = '';
      payload.email = '';
      payload.serverUrl = '';
      clearCredentials();
      setupForm.hidden = true;
      setStatus('Sent to TV', 'Finish signing in on the TV. This page has cleared your details.', '✓');
      helpMessage.textContent = response.accepted
        ? 'You can close this page, or use this phone as a remote.'
        : 'Continue on the TV.';
      continueRemoteButton.hidden = false;
    } catch (error) {
      clearCredentials();
      formError.hidden = false;
      formError.textContent = error.message === 'tv_http_403'
        ? 'This session expired. Scan a new QR code on the TV.'
        : 'Couldn’t reach the TV, so the fields were cleared. Scan a new QR code to try again, or continue on the TV.';
      sendButton.disabled = false;
      sendButton.textContent = 'Send to TV';
      state.sessionToken = null;
    } finally {
      state.sending = false;
    }
  }

  // ---- Remote: connection ----------------------------------------------

  function setConnection(label, tone) {
    remoteConnection.hidden = false;
    remoteConnection.dataset.state = tone;
    remoteConnectionLabel.textContent = label;
  }

  let feedbackTimer = null;
  // Only problems are reported: a working remote is quiet.
  function showProblem(text) {
    remoteFeedback.textContent = text;
    clearTimeout(feedbackTimer);
    feedbackTimer = setTimeout(() => { remoteFeedback.textContent = ''; }, 3000);
  }

  function enterRemoteMode() {
    state.remoteActive = true;
    setupForm.hidden = true;
    continueRemoteButton.hidden = true;
    statusCard.hidden = true;
    clearCredentials();
    pageTitle.textContent = 'Remote';
    remotePanel.hidden = false;
    setConnection('Connected', 'connected');
    applyTextEntry({ active: false });
    startStatusPolling();
  }

  function stopStatusPolling() {
    if (state.statusTimer !== null) {
      clearInterval(state.statusTimer);
      state.statusTimer = null;
    }
  }

  function startStatusPolling() {
    stopStatusPolling();
    void pollRemoteStatus();
    state.statusTimer = setInterval(pollRemoteStatus, STATUS_POLL_MS);
  }

  async function pollRemoteStatus() {
    if (state.polling || !state.remoteActive) return;
    state.polling = true;
    try {
      const result = await pollStatus(state.invitation, state.sessionToken);
      if (!state.remoteActive) return;
      if (isTerminalPhase(result.phase)) {
        enterDisconnected(result.phase === 'expired' ? 'expired' : 'revoked');
        return;
      }
      const active = result.phase === 'active';
      setConnection(active ? 'Connected' : 'Reconnecting…', active ? 'connected' : 'error');
      applyTextEntry({
        active: active && result.textEntryActive === true,
        field: Number.isSafeInteger(result.textField) ? result.textField : 0,
        obscured: result.textObscured === true,
        numeric: result.textNumeric === true,
      });
    } catch (_) {
      // A transient network failure must not look like a working connection.
      if (state.remoteActive) {
        setConnection('No connection', 'error');
        applyTextEntry({ active: false });
      }
    } finally {
      state.polling = false;
    }
  }

  function enterDisconnected(reason) {
    stopStatusPolling();
    state.remoteActive = false;
    state.sessionToken = null;
    remotePanel.hidden = true;
    remoteConnection.hidden = true;
    applyTextEntry({ active: false });
    statusCard.hidden = false;
    pageTitle.textContent = 'Remote';
    const details = {
      expired: ['Session expired', 'Scan a new QR code on the TV.'],
      revoked: ['Disconnected', 'The TV ended this session. Scan a new QR code to reconnect.'],
      disconnected: ['Disconnected', 'Scan the QR code on the TV to connect again.'],
    };
    const [title, message] = details[reason] || details.disconnected;
    setStatus(title, message, '!');
    helpMessage.textContent = 'The TV remote and keyboard always work.';
  }

  // ---- Remote: commands -------------------------------------------------

  // Commands go out one at a time, in order, because the TV accepts each
  // sequence number exactly once and in order. Taps are never dropped while
  // one is in flight; only surplus moves are, so a held or swiped arrow
  // never builds up a lag.
  function enqueue(build, { move = false } = {}) {
    if (!state.remoteActive || !state.sessionToken) return Promise.resolve(null);
    if (move) {
      if (state.queuedMoves >= MAX_QUEUED_MOVES) return Promise.resolve(null);
      state.queuedMoves++;
    }
    const run = state.queue.then(() => send(build)).finally(() => {
      if (move) state.queuedMoves--;
    });
    state.queue = run.catch(() => null);
    return run;
  }

  async function send(build) {
    if (!state.remoteActive || !state.sessionToken) return null;
    // Consume a sequence even if the network fails; a retry must never
    // reuse a number the TV might already have seen.
    const sequence = ++state.sequence;
    const payload = build(sequence);
    try {
      const ack = await sendRemoteCommand(state.invitation, state.sessionToken, payload);
      if (ack && ack.outcome === 'unavailable' &&
          (payload.command === 'togglePlayback' || payload.command === 'seekBy')) {
        showProblem('Nothing is playing on the TV.');
      } else if (ack && ack.outcome === 'invalid') {
        showProblem('The TV didn’t accept that. Try again.');
      }
      return ack;
    } catch (error) {
      if (error.message === 'tv_http_401' || error.message === 'tv_http_403') {
        enterDisconnected('revoked');
      } else if (error.message === 'tv_http_429') {
        showProblem('Slow down a little; the TV is catching up.');
      } else if (state.remoteActive) {
        // Never surface raw error text; it could contain sensitive details.
        setConnection('No connection', 'error');
        showProblem('Couldn’t reach the TV.');
      }
      return null;
    }
  }

  function buzz() {
    if (typeof navigator.vibrate === 'function') navigator.vibrate(8);
  }

  const builders = {
    up: (seq) => buildNavigateCommand(seq, 'up'),
    down: (seq) => buildNavigateCommand(seq, 'down'),
    left: (seq) => buildNavigateCommand(seq, 'left'),
    right: (seq) => buildNavigateCommand(seq, 'right'),
    select: buildSelectCommand,
    back: buildBackCommand,
    togglePlayback: buildTogglePlaybackCommand,
    seekBack: (seq) => buildSeekByCommand(seq, -10),
    seekForward: (seq) => buildSeekByCommand(seq, 10),
  };
  const moves = new Set(['up', 'down', 'left', 'right']);

  function command(name) {
    switch (name) {
      case 'clearText': clearTyping(); return;
      case 'submitText': submitTyping(); return;
      case 'disconnect': void disconnect(); return;
      default: {
        const build = builders[name];
        if (!build) return;
        buzz();
        void enqueue(build, { move: moves.has(name) });
      }
    }
  }

  async function disconnect() {
    const token = state.sessionToken;
    await enqueue(buildDisconnectCommand);
    try {
      if (token) await disconnectFromTv(state.invitation, token);
    } catch (_) {
      // The TV already removed this client when it handled the command.
    }
    enterDisconnected('disconnected');
  }

  // ---- Remote: live typing ---------------------------------------------

  // The phone field mirrors what it has typed into the focused TV field.
  // Each pause sends one edit at the caret, so text already in the TV field
  // stays, and a new TV field starts a fresh edit.
  function applyTextEntry({ active, field = 0, obscured = false, numeric = false }) {
    keyboardButton.disabled = !active;
    if (!active) {
      clearTimeout(state.textTimer);
      remoteTextGroup.hidden = true;
      remoteText.value = '';
      state.textSent = '';
      state.textField = 0;
      return;
    }
    remoteTextGroup.hidden = false;
    if (field !== state.textField) {
      clearTimeout(state.textTimer);
      state.textField = field;
      state.textSent = '';
      remoteText.value = '';
    }
    const type = obscured ? 'password' : 'text';
    if (remoteText.type !== type) remoteText.type = type;
    remoteText.inputMode = numeric ? 'numeric' : 'text';
    $('remoteTextHint').textContent = obscured ? 'Hidden' : 'Live';
  }

  function scheduleTextFlush() {
    clearTimeout(state.textTimer);
    state.textTimer = setTimeout(flushTyping, TEXT_FLUSH_MS);
  }

  function flushTyping() {
    clearTimeout(state.textTimer);
    const value = remoteText.value.slice(0, 256);
    const edit = textEdit(state.textSent, value);
    if (!edit) return;
    state.textSent = value;
    void enqueue((seq) => buildEditTextCommand(seq, edit.deleteCount, edit.text));
  }

  function clearTyping() {
    clearTimeout(state.textTimer);
    remoteText.value = '';
    state.textSent = '';
    void enqueue(buildClearTextCommand);
  }

  function submitTyping() {
    flushTyping();
    void enqueue(buildSubmitTextCommand);
    remoteText.blur();
  }

  // ---- Remote: touch pad -----------------------------------------------

  // Tap an arrow or OK; hold an arrow to repeat; or swipe anywhere on the
  // pad, one step per swipe length, like a touchpad.
  const gesture = { id: null, key: null, x: 0, y: 0, swiping: false, repeated: false, hold: null, repeat: null };

  function endHold() {
    clearTimeout(gesture.hold);
    clearInterval(gesture.repeat);
    gesture.hold = null;
    gesture.repeat = null;
  }

  function onPadDown(event) {
    if (gesture.id !== null || !state.remoteActive) return;
    gesture.id = event.pointerId;
    gesture.key = event.target.closest('.pad-key');
    gesture.x = event.clientX;
    gesture.y = event.clientY;
    gesture.swiping = false;
    gesture.repeated = false;
    pad.setPointerCapture(event.pointerId);
    gesture.key?.classList.add('is-pressed');
    const name = gesture.key?.dataset.command;
    if (moves.has(name)) {
      gesture.hold = setTimeout(() => {
        gesture.repeated = true;
        command(name);
        gesture.repeat = setInterval(() => command(name), HOLD_REPEAT_MS);
      }, HOLD_DELAY_MS);
    }
  }

  function onPadMove(event) {
    if (event.pointerId !== gesture.id || gesture.repeated) return;
    const dx = event.clientX - gesture.x;
    const dy = event.clientY - gesture.y;
    const distance = Math.hypot(dx, dy);
    if (distance < (gesture.swiping ? SWIPE_STEP_PX : SWIPE_START_PX)) return;
    if (!gesture.swiping) {
      gesture.swiping = true;
      endHold();
      gesture.key?.classList.remove('is-pressed');
      pad.classList.add('is-swiping');
    }
    command(Math.abs(dx) > Math.abs(dy) ? (dx > 0 ? 'right' : 'left') : (dy > 0 ? 'down' : 'up'));
    gesture.x = event.clientX;
    gesture.y = event.clientY;
  }

  function onPadUp(event) {
    if (event.pointerId !== gesture.id) return;
    endHold();
    const tapped = event.type === 'pointerup' && !gesture.swiping && !gesture.repeated;
    if (tapped && gesture.key) command(gesture.key.dataset.command);
    gesture.key?.classList.remove('is-pressed');
    pad.classList.remove('is-swiping');
    gesture.id = null;
    gesture.key = null;
  }

  // ---- Start ------------------------------------------------------------

  function showConnectionError(error) {
    const messages = {
      invalid_invitation: 'This QR code isn’t a valid Immich TV code. Scan the one on your TV.',
      pairing_expired: 'This TV session expired. Scan a new QR code.',
      pairing_closed: 'The TV closed this session. Scan a new QR code.',
      pairing_rejected: 'The TV couldn’t accept this connection. Scan a new QR code.',
    };
    setStatus('Couldn’t connect', messages[error.message] || 'Check that the phone and TV are on the same Wi‑Fi, then scan a new QR code.', '!');
    helpMessage.textContent = 'The TV remote and keyboard always work.';
    state.sessionToken = null;
  }

  async function initialize() {
    document.querySelectorAll('input[name="authMethod"]').forEach((input) => input.addEventListener('change', setAuthMode));
    setupForm.addEventListener('submit', submitSetup);
    continueRemoteButton.addEventListener('click', () => {
      if (!state.sessionToken || state.remoteActive) return;
      enterRemoteMode();
    });

    pad.addEventListener('pointerdown', onPadDown);
    pad.addEventListener('pointermove', onPadMove);
    pad.addEventListener('pointerup', onPadUp);
    pad.addEventListener('pointercancel', onPadUp);
    pad.addEventListener('contextmenu', (event) => event.preventDefault());
    for (const button of remotePanel.querySelectorAll('button[data-command]')) {
      button.addEventListener('click', (event) => {
        // Pad keys act on pointer up; a click with no pointer (detail 0) is
        // a keyboard or screen reader, which still works.
        if (button.classList.contains('pad-key') && event.detail !== 0) return;
        command(button.dataset.command);
      });
    }
    keyboardButton.addEventListener('click', () => remoteText.focus());
    remoteText.addEventListener('input', scheduleTextFlush);
    remoteText.addEventListener('keydown', (event) => {
      if (event.key === 'Enter' && !event.isComposing) {
        event.preventDefault();
        submitTyping();
      }
    });

    document.addEventListener('visibilitychange', () => {
      if (!state.remoteActive) return;
      if (document.hidden) stopStatusPolling();
      else startStatusPolling();
    });

    try {
      state.invitation = readInvitation();
      // Scanning the link is the handshake; connect without any button or
      // approval step on either device.
      await requestPairing();
    } catch (error) {
      showConnectionError(error);
    }
    setAuthMode();
    window.addEventListener('pagehide', () => {
      clearCredentials();
      remoteText.value = '';
    }, { once: true });
  }

  initialize();
})();
