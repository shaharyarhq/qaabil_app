import json
import plistlib
import tempfile
import unittest
from pathlib import Path
from firebase_client_config import convert


class FirebaseConfigTest(unittest.TestCase):
    def test_android_extracts_only_public_options_and_rejects_server_keys(self):
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory) / 'config.json'
            source.write_text(json.dumps({'project_info': {'project_id': 'test', 'project_number': '123'}, 'client': [{'client_info': {'android_client_info': {'package_name': 'com.example.qaabil_mobile'}, 'mobilesdk_app_id': '1:123:android:test'}, 'api_key': [{'current_key': 'public-test-key'}]}]}))
            result = convert('android', source)
            self.assertEqual(result['FIREBASE_APP_ID'], '1:123:android:test')
            self.assertEqual(len(result), 4)
            source.write_text(json.dumps({'type': 'service_account', 'private_key': 'never-bundle'}))
            with self.assertRaisesRegex(ValueError, 'must never be bundled'):
                convert('android', source)

    def test_ios_rejects_wrong_bundle(self):
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory) / 'config.plist'
            source.write_bytes(plistlib.dumps({'BUNDLE_ID': 'other.app'}))
            with self.assertRaisesRegex(ValueError, 'existing Qaabil'):
                convert('ios', source)


if __name__ == '__main__':
    unittest.main()
