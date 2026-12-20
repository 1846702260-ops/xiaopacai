import 'package:flutter_test/flutter_test.dart';
import 'package:pocket/legacy.dart';

void main() {
  test('Default profiles preserve provider defaults', () {
    for (final p in presets) {
      expect(optionsFor({'model': p.$3, 'effort': 'auto'}), isEmpty);
    }
    expect(optionsFor({'mode': 'hermes'}), isEmpty);
    expect(levels('openai', 'gpt-4.1-mini'), ['auto']);
  });

  test('OpenAI and DeepSeek use their own thinking parameters', () {
    expect(optionsFor({'model': 'gpt-5-mini', 'effort': 'high'}), {
      'reasoning_effort': 'high',
    });
    expect(optionsFor({'model': 'deepseek-v4-flash', 'effort': 'none'}), {
      'thinking': {'type': 'disabled'},
    });
    expect(optionsFor({'model': 'deepseek-v4-pro', 'effort': 'max'}), {
      'thinking': {'type': 'enabled'},
      'reasoning_effort': 'max',
    });
  });

  test('Hermes passes through route and nested reasoning', () {
    expect(
      optionsFor({'mode': 'hermes', 'route': 'my-model', 'effort': 'medium'}),
      {
        'model': 'my-model',
        'model_options': {
          'reasoning': {'enabled': true, 'effort': 'medium'},
        },
      },
    );
    expect(optionsFor({'mode': 'hermes', 'effort': 'none'}), {
      'model_options': {
        'reasoning': {'enabled': false},
      },
    });
  });
}
