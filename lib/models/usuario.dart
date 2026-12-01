class Usuario {
  final int? id;
  final String? uid;
  final String nome;
  final String email;
  final String senha;

  Usuario({
    this.id,
    this.uid,
    required this.nome,
    required this.email,
    required this.senha,
  });

  factory Usuario.fromMap(Map<String, dynamic> map) {
    return Usuario(
      id: map['id'] as int?,
      uid: map['uid'] as String?,
      nome: map['nome'] as String,
      email: map['email'] as String,
      senha: map['senha'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'uid': uid,
      'nome': nome,
      'email': email,
      'senha': senha,
    };
  }
}