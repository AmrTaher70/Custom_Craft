# Test designs for similar products

Nineteen designs, made with the real studio, to see whether the search finds products that really look
like them: black and white, illustrated, vintage, letters only, floral, geometric, many colors, and
more. The last seven
were made after the limits were set, to check them with designs that nothing was tuned for. The pictures in `art` are made by AI for this purpose.

```
flutter build web -t tool/similar_cases/main.dart -o /tmp/similar_cases/web
node tool/similar_cases/serve.mjs /tmp/similar_cases/web /tmp/similar_cases/out
```

Open http://127.0.0.1:8151 once (`?only=cat,surf` for some of them). Each design is saved as four files: the product, the print alone,
the picture of the search, and what was measured. Send them to `/shop/look`, `/shop/search` and
`/shop/compare` of `ai_server`, and look at the photos that come back. A successful answer says
nothing. Judge every photo by eye, also the rejected ones, and only then change the limits in
`ai_server/src/shopping/compare.js`.
