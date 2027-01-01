# eciton-s3

Files in Amazon S3, Cloudflare R2 and other object storage that speaks the same protocol, for
[Eciton](https://github.com/bllyanos/eciton-lang).

**Status: experimental**, like Eciton itself. The API can change with every version. It needs Eciton 0.12.

## Installation

```sh
eciton add github.com/bllyanos/eciton-s3
```

## Usage

```eciton
import io
import s3

fn work() Result[Void, String] do
  bucket = s3.Bucket(
    endpoint: "https://s3.eu-central-1.amazonaws.com",
    region: "eu-central-1",
    name: "photos",
    access_key: "the access key",
    secret_key: "the secret key",
  )
  s3.put(bucket, "notes/1.txt", b"hello", "text/plain")?
  io.print(s3.get(bucket, "notes/1.txt")?)                # Some(b"hello")
  for object in s3.list(bucket, "notes/")? do
    io.print(object.key, object.size)
  end
  s3.delete(bucket, "notes/1.txt")
end
```

| | |
| --- | --- |
| `put`, `get`, `exists`, `delete` | one object, in memory |
| `upload(bucket, key, path)`, `download(bucket, key, path)` | large files, piece by piece |
| `list(bucket, prefix)`, `fold` | all objects whose key begins with something |
| `url(bucket, key, lifetime)` | a link that lets anybody read one object for a while |
| `upload_url(bucket, key, lifetime)` | a link to which a browser can send a file directly |

| Storage | `endpoint` | `region` |
| --- | --- | --- |
| Amazon S3 | `https://s3.eu-central-1.amazonaws.com` | `eu-central-1` |
| Cloudflare R2 | `https://<account>.r2.cloudflarestorage.com` | `auto` |
| SeaweedFS, Garage, MinIO | the address of the server | what it is set to |

## Good to know

- **Keys can have any character**, also spaces. Only parts that are `.` or `..` are refused, as `a/../b` may end up somewhere else,
  and so is an empty key. `url` and `upload_url` crash with such a key, so check the names that users choose.
- **Links are calculated**, without asking the storage. They work for seven days at most.
- **A download that fails** leaves nothing behind, and does not touch a file that was there.
- **Not included**: uploads in parts, so 5 GB is the most for one file, and settings of buckets.

## Development

```sh
eciton test      # the signatures, with the examples from the documentation of AWS
./test.sh        # everything, with SeaweedFS and Garage in Docker
```

It has not been tried with Amazon S3 and Cloudflare R2 themselves yet.

## License

MIT or Apache-2.0, as you like.
