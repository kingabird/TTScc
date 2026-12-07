# Third-Party Components and License Scope

[简体中文](THIRD_PARTY_NOTICES.md) | English

TTScc's [MIT License](LICENSE) applies to the client, task scripts, adapter scripts, and related documentation authored for this project. It does not grant rights to third-party software, models, trademarks, text, or reference audio.

This project distributes source code only, with no prebuilt App download. Neither the source repository nor the local build process bundles IndexTTS source code, a Python environment, or model weights. Speech generation calls a separate IndexTTS installation supplied by the user. This separation does not exempt users from upstream license obligations.

## IndexTTS 2.5

- Project: [IndexTTS by IndexTeam / Bilibili](https://github.com/index-tts/index-tts). TTScc is an independent client, not an official upstream product or an indication of upstream endorsement.
- Validated source revision: `ee40fa7d6c6b8a2c7f06105f9f1e65775b74868c`.
- This revision uses the bilibili Model Use License Agreement. Its definition of the model includes weights, final code, and other specified components. Original texts: [Chinese](https://github.com/index-tts/index-tts/blob/ee40fa7d6c6b8a2c7f06105f9f1e65775b74868c/LICENSE_ZH.txt) and [English](https://github.com/index-tts/index-tts/blob/ee40fa7d6c6b8a2c7f06105f9f1e65775b74868c/LICENSE). It must not be treated as MIT or as an unrestricted commercial-use license.
- Model: [IndexTeam/IndexTTS-2.5](https://huggingface.co/IndexTeam/IndexTTS-2.5/tree/c39ce5ba981572cb187443877ff559dfb246ce63). The validated snapshot is `c39ce5ba981572cb187443877ff559dfb246ce63`. Its model card specifies `bilibili-model-license`; read the license included with that snapshot before use.

There is a material difference between the upstream language versions. Section 2.2 of the Chinese text at the source revision above requires a separate upstream commercial license if the user or its affiliates had products or services with more than **100 million monthly active users** in the preceding calendar month, or more than **RMB 100 million in annual revenue** in the preceding calendar year. The English text states a revenue threshold of RMB 1 billion, but its Section 9 explicitly makes the Chinese version controlling in a conflict. Do not rely solely on the English revenue threshold to determine whether separate authorization is required.

The agreement also addresses preservation of license and copyright notices, downstream obligations when distributing models or derivative works, model-training uses, and use of outputs. These are highlights only; the complete upstream agreement for the version in use governs. TTScc's MIT License does not override or replace those terms. This notice is explanatory and is not a replacement translation of the upstream agreement.

## Other runtime dependencies and input content

Python dependencies installed by IndexTTS and downloaded auxiliary models remain subject to their respective licenses. TTScc's use of MIT does not change those licenses. Users must separately obtain any required permissions for text, reference audio, and use of voices; this project's license grants no rights to that content.
