/// Argon2id 參數，序列化後存進 vault_meta.kdf_params。
///
/// [memory] 單位是 KiB（cryptography 套件的 Argon2id 定義），
/// 64MB = 65536。詳見規畫書 3.3 節的建議值。
class KdfParams {
  const KdfParams({
    required this.memory,
    required this.iterations,
    required this.parallelism,
    this.hashLength = 32,
  });

  factory KdfParams.fromJson(Map<String, dynamic> json) => KdfParams(
        memory: json['memory'] as int,
        iterations: json['iterations'] as int,
        parallelism: json['parallelism'] as int,
        hashLength: json['hashLength'] as int? ?? 32,
      );

  /// 規畫書建議值：memory >= 64MB, iterations >= 3。
  static const KdfParams recommended = KdfParams(
    memory: 65536,
    iterations: 3,
    parallelism: 4,
  );

  final int memory;
  final int iterations;
  final int parallelism;
  final int hashLength;

  Map<String, dynamic> toJson() => {
        'memory': memory,
        'iterations': iterations,
        'parallelism': parallelism,
        'hashLength': hashLength,
      };
}
