# Independent control (experimental)

Based on Joyride's opt-in session lifecycle and bounded execution idea, adapted to the existing native iPhone runtime rather than copying Android-specific code.

- Open Independent control from the home screen. No Skydive account is required for this entry point.
- On-device commands use local OCR and existing validated input actions. Try `tap Wi-Fi`, `scroll down`, or `type Hello` in a safe test app.
- OpenAI API vision uses the existing Responses API adapter, with a separately billed API key entered in the panel, and explicit consent for each run. Key is not persisted; the runtime may retain it in process memory until replaced. No automatic fallback or access-control bypass is implemented.
- Pair only your own iPhone and use a non-sensitive app. Arm the run explicitly, switch to that app within 30 seconds, and return to stop. A native run has the existing 22-second limit and AI input limit.
- Skydive signaling and its eligibility checks remain unchanged. HTTP 403 can still occur in the separate live voice mode.

Reference: [Joyride](https://github.com/fundotinc/joyride) (MIT); specifically the bounded session and explicit stop design. No Android code or branding copied.

### Device verification checklist
1. While signed out of ChatGPT, open Independent control and verify setup is available.
2. Pair, enter `scroll down`, arm and switch to a non-sensitive scroll view; observe a single gesture.
3. Arm without switching and verify it expires. Return during a run and confirm no further actions.
4. Check invalid commands cannot arm. Confirm API mode cannot arm without a key and explicit screenshot consent.
5. On a non-sensitive screen, test API vision with an authorized key (may incur charges). Verify the run ends within limits and refuses sensitive tasks.
6. Confirm the original Skydive sign-in and voice flow are unchanged.
