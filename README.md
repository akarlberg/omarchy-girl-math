# Girl Math for Omarchy

A bar widget for the [Omarchy](https://omarchy.org) shell that translates girl math into actual math.

![Girl Math panel](screenshot.png)

Click the calculator in the bar and pick a calculator. Each one shows **her math** next to the **actual math**:

| Calculator | Her math | Actual math |
|---|---|---|
| Be there at | 16:00 | 18:00 |
| Ready in 5 | 5 minutes | 45 minutes (× 9) |
| Real price | what she says it cost | × π at least, × π² for handbags |
| 2 for 1 | saved the price | saved 0, spent the price |
| On sale | saved 30%, now free to spend elsewhere | spent 70% |
| Gift card | cost 0 | cost the full amount |
| Returns | money made | made 0, your own money back |
| Boys' weekend | 5 days alone with the kids (Thursday and Monday included) | 2.5 days, leaving Friday afternoon |

For entertainment only. Close it before she looks over your shoulder.

## Install

```bash
omarchy plugin add https://github.com/akarlberg/omarchy-girl-math.git --enable
```

Update it later with `omarchy plugin update kalle.girl-math`.

## Use

- **↑ / ↓** switches calculator
- **Enter** moves between fields
- **Esc** closes

Times can be typed as `16:00`, `4pm` or `4:30 PM`. Prices can be typed as `1299`, `1.299,50` or `1,299.50`.

It follows the Omarchy theme and language. It ships in English and Danish. Other languages fall back to English, and a translation is one more JSON file in `i18n/`.

Nothing runs in the background, nothing goes over the network, and nothing is saved.

## Develop

The math lives in `Model.js`, apart from the QML, so it can be tested with node:

```bash
node tests/model.test.js
omarchy plugin validate .
```

## License

MIT
