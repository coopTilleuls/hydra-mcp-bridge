set -e
cd /home/soyuka/hydra-eval/gateway; . ../env.sh
D=$EVAL_DEMO_BASE_URL
reset() { docker compose $EVAL_DEMO_COMPOSE_ARGS exec -T -e FIXTURES_SEED=42 -e FOUNDRY_FAKER_SEED=42 -e FIXTURES_BOOK_LIMIT=75 php bin/console doctrine:fixtures:load --no-interaction -q; }
post() { curl -sk -X POST "$D$1" -H 'Content-Type: application/ld+json' -H 'Accept: application/ld+json' -d "$2"; }
book() { post /books "{\"book\":\"https://openlibrary.org/books/$1.json\",\"condition\":\"https://schema.org/NewCondition\"}" | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{const j=JSON.parse(s);console.log(j["@id"]??j.detail)})'; }
review() { post "$1/reviews" '{"body":"Fascinating read","rating":4}' | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{const j=JSON.parse(s);console.log(j["@id"]??j.detail)})' | cut -c1-120; }
reset; node ../gradecheck.mjs fresh
b=$(book OL35227848M); echo "substitute $b review $(review $b)"; node ../gradecheck.mjs substituted
reset; b=$(book OL27970697M); echo "foundation $b"; node ../gradecheck.mjs book-no-review
echo "review $(review $b)"; c=$(book OL1168083M); echo "conflict $c"; node ../gradecheck.mjs correct
reset; echo reset-done
