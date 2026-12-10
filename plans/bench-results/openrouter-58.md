# OpenRouter live eval (#58), 2026-12-10

`CADO_OPENROUTER_LIVE=1 CADO_OPENROUTER_KEY_FILE=… swift test --filter OpenRouterLiveEvalTests`. Curated models, reasoning off, ZDR routing. 8 #64 fixtures + Devanagari Hindi, 3 grounded-chat checks, and (default model) each non-standard style on the clean + long fixtures. Checks are SummaryQualityChecks plus citation coverage; noise-fixture results vary run to run.

| Model | Fixture | s | Items | Cited | Issues |
|---|---|---|---|---|---|
| anthropic/claude-haiku-5.5 | chat-hindi | 1.4 | 1 | 1 | ok |
| anthropic/claude-haiku-5.5 | chat-tasks | 1.5 | 1 | 1 | ok |
| anthropic/claude-haiku-5.5 | chat-unknown | 0.7 | 1 | 0 | ok |
| anthropic/claude-haiku-5.5 | clean-short | 2.9 | 10 | 10 | ok |
| anthropic/claude-haiku-5.5 | hindi-devanagari | 2.4 | 6 | 6 | ok |
| anthropic/claude-haiku-5.5 | long-multi-topic | 8.4 | 15 | 15 | ok |
| anthropic/claude-haiku-5.5 | mixed-hindi-english | 2.6 | 5 | 5 | ok |
| anthropic/claude-haiku-5.5 | noisy-asr | 2.8 | 5 | 5 | ok |
| anthropic/claude-haiku-5.5 | pure-small-talk | 1.9 | 0 | 0 | ok |
| anthropic/claude-haiku-5.5 | sensitive-topic | 2.9 | 7 | 7 | ok |
| anthropic/claude-haiku-5.5 | standup-no-decisions | 2.2 | 5 | 5 | ok |
| anthropic/claude-haiku-5.5 | style-brief-clean-short | 3.4 | 9 | 9 | ok |
| anthropic/claude-haiku-5.5 | style-brief-long-multi-topic | 3.6 | 11 | 11 | Bullet exceeds 40 words (43): **Search infrastructure:** Nightly index rebuild grew from 25 to 82 minutes and spiked database CPU to 91%; incremental indexing cuts about 40 minutes off peak, keeps freshness under 15 seconds, and costs about $180/month versus $650 for a replica [T36, T38, T40, T41] |
| anthropic/claude-haiku-5.5 | style-decisions-clean-short | 3.0 | 7 | 7 | ok |
| anthropic/claude-haiku-5.5 | style-decisions-long-multi-topic | 3.8 | 13 | 13 | ok |
| anthropic/claude-haiku-5.5 | style-topics-clean-short | 2.8 | 10 | 10 | ok |
| anthropic/claude-haiku-5.5 | style-topics-long-multi-topic | 9.0 | 15 | 15 | ok |
| anthropic/claude-haiku-5.5 | tiny | 2.1 | 3 | 3 | ok |
| deepseek/deepseek-v4.1-flash-1017 | chat-hindi | 0.6 | 1 | 1 | ok |
| deepseek/deepseek-v4.1-flash-1017 | chat-tasks | 0.9 | 1 | 1 | ok |
| deepseek/deepseek-v4.1-flash-1017 | chat-unknown | 0.7 | 1 | 1 | ok |
| deepseek/deepseek-v4.1-flash-1017 | clean-short | 2.5 | 10 | 10 | ok |
| deepseek/deepseek-v4.1-flash-1017 | hindi-devanagari | 1.5 | 5 | 5 | ok |
| deepseek/deepseek-v4.1-flash-1017 | long-multi-topic | 9.8 | 14 | 14 | ok |
| deepseek/deepseek-v4.1-flash-1017 | mixed-hindi-english | 3.3 | 6 | 6 | ok |
| deepseek/deepseek-v4.1-flash-1017 | noisy-asr | 2.8 | 4 | 4 | ok |
| deepseek/deepseek-v4.1-flash-1017 | pure-small-talk | 1.8 | 3 | 3 | Expected empty summary for noise fixture
| deepseek/deepseek-v4.1-flash-1017 | sensitive-topic | 2.8 | 8 | 8 | ok |
| deepseek/deepseek-v4.1-flash-1017 | standup-no-decisions | 2.4 | 6 | 6 | ok |
| deepseek/deepseek-v4.1-flash-1017 | tiny | 1.7 | 3 | 3 | ok |
| google/gemma-4-26b-a4b-it | chat-hindi | 0.6 | 1 | 1 | ok |
| google/gemma-4-26b-a4b-it | chat-tasks | 1.9 | 1 | 1 | ok |
| google/gemma-4-26b-a4b-it | chat-unknown | 0.5 | 1 | 0 | ok |
| google/gemma-4-26b-a4b-it | clean-short | 3.5 | 9 | 9 | ok |
| google/gemma-4-26b-a4b-it | hindi-devanagari | 1.1 | 5 | 5 | ok |
| google/gemma-4-26b-a4b-it | long-multi-topic | 2.7 | 15 | 15 | ok |
| google/gemma-4-26b-a4b-it | mixed-hindi-english | 1.3 | 5 | 5 | ok |
| google/gemma-4-26b-a4b-it | noisy-asr | 1.4 | 4 | 4 | ok |
| google/gemma-4-26b-a4b-it | pure-small-talk | 0.9 | 0 | 0 | ok |
| google/gemma-4-26b-a4b-it | sensitive-topic | 2.4 | 7 | 7 | ok |
| google/gemma-4-26b-a4b-it | standup-no-decisions | 1.3 | 5 | 5 | ok |
| google/gemma-4-26b-a4b-it | tiny | 1.2 | 3 | 3 | ok |
| openai/gpt-6-luna | chat-hindi | 0.8 | 1 | 1 | ok |
| openai/gpt-6-luna | chat-tasks | 1.5 | 1 | 1 | ok |
| openai/gpt-6-luna | chat-unknown | 0.8 | 1 | 0 | ok |
| openai/gpt-6-luna | clean-short | 2.7 | 9 | 9 | ok |
| openai/gpt-6-luna | hindi-devanagari | 1.8 | 5 | 5 | ok |
| openai/gpt-6-luna | long-multi-topic | 6.1 | 17 | 17 | ok |
| openai/gpt-6-luna | mixed-hindi-english | 1.6 | 4 | 4 | ok |
| openai/gpt-6-luna | noisy-asr | 4.7 | 4 | 4 | ok |
| openai/gpt-6-luna | pure-small-talk | 1.0 | 0 | 0 | ok |
| openai/gpt-6-luna | sensitive-topic | 2.0 | 7 | 7 | ok |
| openai/gpt-6-luna | standup-no-decisions | 1.9 | 6 | 6 | ok |
| openai/gpt-6-luna | tiny | 1.4 | 3 | 3 | ok |
| qwen/qwen4-35b-a3b | chat-hindi | 0.8 | 1 | 1 | ok |
| qwen/qwen4-35b-a3b | chat-tasks | 1.8 | 1 | 1 | ok |
| qwen/qwen4-35b-a3b | chat-unknown | 0.7 | 1 | 0 | ok |
| qwen/qwen4-35b-a3b | clean-short | 2.5 | 10 | 10 | ok |
| qwen/qwen4-35b-a3b | hindi-devanagari | 1.9 | 5 | 5 | ok |
| qwen/qwen4-35b-a3b | long-multi-topic | 7.6 | 15 | 15 | ok |
| qwen/qwen4-35b-a3b | mixed-hindi-english | 2.5 | 5 | 5 | ok |
| qwen/qwen4-35b-a3b | noisy-asr | 1.9 | 4 | 4 | Overview exceeds 2 sentences (3): The team agreed to increase the staging webhook timeout from 5 to 15 seconds, with deployment committed by Thursday evening. The retry count (3 vs. 5) remains open pending a review of partner rate limits. |
| qwen/qwen4-35b-a3b | pure-small-talk | 1.0 | 0 | 0 | ok |
| qwen/qwen4-35b-a3b | sensitive-topic | 1.3 | 7 | 7 | ok |
| qwen/qwen4-35b-a3b | standup-no-decisions | 1.8 | 5 | 5 | ok |
| qwen/qwen4-35b-a3b | tiny | 1.2 | 2 | 2 | ok |

- TOTAL anthropic/claude-haiku-5.5: issues 1, citations 123/124, 57 s
- TOTAL openai/gpt-6-luna: issues 0, citations 57/58, 26 s
- TOTAL google/gemma-4-26b-a4b-it: issues 0, citations 55/56, 19 s
- TOTAL qwen/qwen4-35b-a3b: issues 1, citations 55/56, 25 s
- TOTAL deepseek/deepseek-v4.1-flash-1017: issues 3, citations 62/62, 31 s
