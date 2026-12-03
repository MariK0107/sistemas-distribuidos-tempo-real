
#!/bin/sh
set -eu

cd /certs

echo "Gerando autoridade certificadora..."

openssl req -x509 -newkey rsa:4096 -nodes \
  -keyout ca.key \
  -out ca.crt \
  -days 3650 \
  -subj "/CN=SDTR OpenLDAP Lab CA"

for NODE in provider consumer; do
  echo "Gerando certificado para $NODE..."

  openssl req -new -newkey rsa:2048 -nodes \
    -keyout "$NODE.key" \
    -out "$NODE.csr" \
    -subj "/CN=$NODE" \
    -addext "subjectAltName=DNS:$NODE"

  openssl x509 -req \
    -in "$NODE.csr" \
    -CA ca.crt \
    -CAkey ca.key \
    -CAcreateserial \
    -out "$NODE.crt" \
    -days 365 \
    -sha256 \
    -copy_extensions copy

  rm "$NODE.csr"
done

rm -f ca.key ca.srl

echo "Certificados gerados com sucesso!"
