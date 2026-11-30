class AppConstants {
  static const String appName = 'SPP Mobile';
  static const String appVersion = '1.0.0';

  // Key for local storage
  static const String keyToken = 'spp_jwt_token';
  static const String keyUser = 'spp_user_data';

  // Endpoint backend is fixed to the project's Ngrok tunnel.
  static const String baseUrl =
      'https://moistness-provoking-company.ngrok-free.dev/spp_api/public/index.php/api';

  // Endpoints
  static const String loginEndpoint = '/auth/login';
  static const String profileEndpoint = '/siswa/profile';
  static const String tagihanEndpoint = '/siswa/tagihan';
  static const String bayarEndpoint = '/siswa/bayar';
  static const String riwayatEndpoint = '/siswa/riwayat';
  static const String midtransSnapEndpoint = '/siswa/midtrans/snap-token';
  static const String midtransStatusEndpoint = '/siswa/midtrans/status';

  // Bank Destination List for manual transfer
  static const List<Map<String, String>> bankList = [
    {
      'bank': 'Bank BCA',
      'rekening': '8830 1928 33',
      'atas_nama': 'Lembaga SPP Bimbel',
      'logo_text': 'BCA',
    },
    {
      'bank': 'Bank Mandiri',
      'rekening': '137 00 1928374 1',
      'atas_nama': 'Lembaga SPP Bimbel',
      'logo_text': 'MANDIRI',
    },
    {
      'bank': 'Bank BRI',
      'rekening': '0123 01 098765 50 8',
      'atas_nama': 'Lembaga SPP Bimbel',
      'logo_text': 'BRI',
    },
  ];
}
