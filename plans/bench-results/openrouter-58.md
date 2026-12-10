# OpenRouter live eval (#58), 2026-12-10

`CADO_OPENROUTER_LIVE=1 CADO_OPENROUTER_KEY_FILE=… swift test --filter OpenRouterLiveEvalTests`. Reasoning off, ZDR routing. 8 #64 fixtures + Devanagari Hindi, 4 grounded-chat checks (tasks, unanswerable, topic, Hinglish), and (default model) each non-standard style on the clean + long fixtures. Text fixtures only: this measures the summarizer, not speech recognition (Hindi recognition is covered by plans/multilingual-tiers-61.md). Noise-fixture results vary run to run.

Curated after this eval: claude-haiku-5.5 (default), gpt-6-luna, qwen4-35b-a3b. Dropped: deepseek-v4.1-flash-1017 and gemma-4-26b-a4b-it, which invented items for the small-talk-only meeting (DeepSeek 1 of 2 runs, Gemma 2 of 3). The 3-sentence overview flags on noisy-asr count "vs." as a sentence end.

| Model | Fixture | s | Items | Cited | Issues |
|---|---|---|---|---|---|
| anthropic/claude-haiku-5.5 | chat-hindi | 1.5 | 1 | 1 | ok |
| anthropic/claude-haiku-5.5 | chat-tasks | 1.4 | 1 | 1 | ok |
| anthropic/claude-haiku-5.5 | chat-topic | 1.7 | 1 | 1 | ok |
| anthropic/claude-haiku-5.5 | chat-unknown | 0.9 | 1 | 0 | ok |
| anthropic/claude-haiku-5.5 | clean-short | 3.4 | 10 | 10 | ok |
| anthropic/claude-haiku-5.5 | hindi-devanagari | 2.2 | 5 | 5 | ok |
| anthropic/claude-haiku-5.5 | long-multi-topic | 7.5 | 15 | 15 | ok |
| anthropic/claude-haiku-5.5 | mixed-hindi-english | 2.1 | 4 | 4 | ok |
| anthropic/claude-haiku-5.5 | noisy-asr | 2.3 | 4 | 4 | ok |
| anthropic/claude-haiku-5.5 | pure-small-talk | 1.0 | 0 | 0 | ok |
| anthropic/claude-haiku-5.5 | sensitive-topic | 2.6 | 7 | 7 | ok |
| anthropic/claude-haiku-5.5 | standup-no-decisions | 2.8 | 5 | 5 | ok |
| anthropic/claude-haiku-5.5 | style-brief-clean-short | 3.0 | 10 | 10 | ok |
| anthropic/claude-haiku-5.5 | style-brief-long-multi-topic | 2.8 | 8 | 8 | Bullet exceeds 40 words (43): **Search infrastructure:** Nightly index rebuild grew from 25 to 82 minutes and spiked DB CPU to 91%; incremental updates cut about 40 minutes of peak CPU and keep freshness under 15 seconds for about $180/month versus $650/month for a replica [T36, T38, T40] |
| anthropic/claude-haiku-5.5 | style-decisions-clean-short | 3.2 | 7 | 7 | ok |
| anthropic/claude-haiku-5.5 | style-decisions-long-multi-topic | 3.2 | 12 | 12 | ok |
| anthropic/claude-haiku-5.5 | style-topics-clean-short | 2.8 | 10 | 10 | ok |
| anthropic/claude-haiku-5.5 | style-topics-long-multi-topic | 7.0 | 15 | 15 | ok |
| anthropic/claude-haiku-5.5 | tiny | 1.7 | 3 | 3 | ok |
| google/gemma-4-26b-a4b-it | chat-hindi | 1.4 | 1 | 1 | ok |
| google/gemma-4-26b-a4b-it | chat-tasks | 1.8 | 1 | 1 | ok |
| google/gemma-4-26b-a4b-it | chat-topic | 1.2 | 1 | 1 | ok |
| google/gemma-4-26b-a4b-it | chat-unknown | 0.8 | 1 | 0 | ok |
| google/gemma-4-26b-a4b-it | clean-short | 3.1 | 9 | 9 | ok |
| google/gemma-4-26b-a4b-it | hindi-devanagari | 1.2 | 5 | 5 | ok |
| google/gemma-4-26b-a4b-it | long-multi-topic | 3.3 | 16 | 16 | ok |
| google/gemma-4-26b-a4b-it | mixed-hindi-english | 2.5 | 5 | 5 | ok |
| google/gemma-4-26b-a4b-it | noisy-asr | 1.3 | 4 | 4 | ok |
| google/gemma-4-26b-a4b-it | pure-small-talk | 2.0 | 1 | 1 | Expected empty summary for noise fixture
| google/gemma-4-26b-a4b-it | sensitive-topic | 1.5 | 7 | 7 | ok |
| google/gemma-4-26b-a4b-it | standup-no-decisions | 1.5 | 5 | 5 | ok |
| google/gemma-4-26b-a4b-it | tiny | 1.0 | 3 | 3 | ok |
| openai/gpt-6-luna | chat-hindi | 0.8 | 1 | 1 | ok |
| openai/gpt-6-luna | chat-tasks | 1.5 | 1 | 1 | ok |
| openai/gpt-6-luna | chat-topic | 1.0 | 1 | 1 | ok |
| openai/gpt-6-luna | chat-unknown | 0.8 | 1 | 0 | ok |
| openai/gpt-6-luna | clean-short | 3.1 | 9 | 9 | ok |
| openai/gpt-6-luna | hindi-devanagari | 1.7 | 5 | 5 | ok |
| openai/gpt-6-luna | long-multi-topic | 5.8 | 16 | 16 | ok |
| openai/gpt-6-luna | mixed-hindi-english | 1.7 | 4 | 4 | ok |
| openai/gpt-6-luna | noisy-asr | 1.8 | 4 | 4 | ok |
| openai/gpt-6-luna | pure-small-talk | 1.2 | 0 | 0 | ok |
| openai/gpt-6-luna | sensitive-topic | 2.2 | 7 | 7 | ok |
| openai/gpt-6-luna | standup-no-decisions | 1.7 | 6 | 6 | ok |
| openai/gpt-6-luna | tiny | 1.3 | 3 | 3 | ok |
| qwen/qwen4-35b-a3b | chat-hindi | 0.8 | 1 | 1 | ok |
| qwen/qwen4-35b-a3b | chat-tasks | 1.1 | 1 | 1 | ok |
| qwen/qwen4-35b-a3b | chat-topic | 1.1 | 1 | 1 | ok |
| qwen/qwen4-35b-a3b | chat-unknown | 0.8 | 1 | 0 | ok |
| qwen/qwen4-35b-a3b | clean-short | 4.0 | 10 | 10 | ok |
| qwen/qwen4-35b-a3b | hindi-devanagari | 1.6 | 6 | 6 | ok |
| qwen/qwen4-35b-a3b | long-multi-topic | 9.2 | 16 | 16 | ok |
| qwen/qwen4-35b-a3b | mixed-hindi-english | 1.4 | 6 | 6 | ok |
| qwen/qwen4-35b-a3b | noisy-asr | 1.5 | 4 | 4 | Overview exceeds 2 sentences (3): The team agreed to increase the staging webhook timeout from 5 to 15 seconds, with deployment by Thursday. The retry count (3 vs. 5) remains open pending a review of partner rate limits. |
| qwen/qwen4-35b-a3b | pure-small-talk | 1.8 | 0 | 0 | ok |
| qwen/qwen4-35b-a3b | sensitive-topic | 1.5 | 7 | 7 | ok |
| qwen/qwen4-35b-a3b | standup-no-decisions | 2.4 | 6 | 6 | ok |
| qwen/qwen4-35b-a3b | tiny | 1.2 | 2 | 2 | ok |

- TOTAL anthropic/claude-haiku-5.5: issues 1, citations 118/119, 53 s
- TOTAL openai/gpt-6-luna: issues 0, citations 57/58, 25 s
- TOTAL google/gemma-4-26b-a4b-it: issues 3, citations 58/59, 23 s
- TOTAL qwen/qwen4-35b-a3b: issues 1, citations 60/61, 29 s
