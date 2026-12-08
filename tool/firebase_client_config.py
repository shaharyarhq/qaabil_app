"""Convert Firebase's public mobile config into Flutter build options."""
import argparse
import json
import os
import plistlib
from pathlib import Path


def convert(platform, source):
    if platform == 'android':
        data = json.loads(Path(source).read_text())
        if 'private_key' in data or data.get('type') == 'service_account':
            raise ValueError('Server credentials must never be bundled in the app.')
        project = data['project_info']
        clients = [c for c in data['client'] if c['client_info'].get('android_client_info', {}).get('package_name') == 'com.example.qaabil_mobile']
        if len(clients) != 1:
            raise ValueError('Config does not identify the existing Qaabil Android package.')
        client = clients[0]
        result = {'FIREBASE_API_KEY': client['api_key'][0]['current_key'],
                  'FIREBASE_APP_ID': client['client_info']['mobilesdk_app_id'],
                  'FIREBASE_PROJECT_ID': project['project_id'],
                  'FIREBASE_SENDER_ID': str(project['project_number'])}
    else:
        with Path(source).open('rb') as stream:
            data = plistlib.load(stream)
        if data.get('BUNDLE_ID') != 'com.example.qaabilMobile':
            raise ValueError('Config does not identify the existing Qaabil iPhone bundle.')
        result = {'FIREBASE_API_KEY': data['API_KEY'], 'FIREBASE_APP_ID': data['GOOGLE_APP_ID'],
                  'FIREBASE_PROJECT_ID': data['PROJECT_ID'], 'FIREBASE_SENDER_ID': str(data['GCM_SENDER_ID'])}
    if not all(isinstance(value, str) and value.strip() for value in result.values()):
        raise ValueError('Firebase client config is incomplete.')
    return result


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('platform', choices=['android', 'ios'])
    parser.add_argument('source')
    parser.add_argument('output')
    args = parser.parse_args()
    try:
        options = convert(args.platform, args.source)
    except (KeyError, ValueError, plistlib.InvalidFileException) as error:
        parser.exit(2, f'Invalid Firebase client configuration: {error}\n')
    output = Path(args.output)
    output.parent.mkdir(parents=True, exist_ok=True)
    fd = os.open(output, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, 'w') as stream:
        json.dump(options, stream, indent=2)
        stream.write('\n')
    print(f'Wrote {args.platform} client build options to {output}')
