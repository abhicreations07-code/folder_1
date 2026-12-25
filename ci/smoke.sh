mkdir -p out; df -h / | tail -1
(cd ci && npm init -y >/dev/null 2>&1; npm i miniflare@4 >/dev/null 2>&1; exec node srv.mjs > ../out/srv.txt 2>&1) &
N=$!
sleep 20; cat out/srv.txt; curl -s -m 5 http://127.0.0.1:8787/ping; echo
timeout 900 flutter test integration_test/bills_test.dart -d emulator-5554 --dart-define=CLOUD=http://10.0.2.2:8787 2>&1 | tee out/bills.txt
kill $N; pkill -f srv.mjs; pkill workerd; df -h / | tail -1; true
