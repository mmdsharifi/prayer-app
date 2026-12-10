import 'blob_store.dart';

Future<BlobStore> openPlatformBlobStore() async => MemoryBlobStore();
