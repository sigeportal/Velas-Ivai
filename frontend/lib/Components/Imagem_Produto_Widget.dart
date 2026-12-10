import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Services/ProdutosService.dart';

class ImagemProdutoWidget extends StatefulWidget {
  final int codProduto;
  final double? altura;
  final double? largura;

  const ImagemProdutoWidget({
    Key? key,
    required this.codProduto,
    this.altura = 100.0,
    this.largura = 80.0,
  }) : super(key: key);

  @override
  State<ImagemProdutoWidget> createState() => _ImagemProdutoWidgetState();
}

class _ImagemProdutoWidgetState extends State<ImagemProdutoWidget> {
  final produtosService = ProdutosService();
  late Future<String?> _fotoFuture;

  @override
  void initState() {
    super.initState();
    _fotoFuture = produtosService.fetchFotoProduto(widget.codProduto);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.altura,
      width: widget.largura,
      child: ClipRRect(
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(8.0),
          topLeft: Radius.circular(8.0),
        ),
        child: FutureBuilder<String?>(
          future: _fotoFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.done) {
              // Verifica se tem dados válidos em Base64
              if (snapshot.hasData &&
                  snapshot.data != null &&
                  snapshot.data!.isNotEmpty) {
                try {
                  final base64String = snapshot.data!.contains(',')
                      ? snapshot.data!.split(',').last
                      : snapshot.data!;

                  return Image.memory(
                    base64Decode(base64String),
                    fit: BoxFit.cover,
                    height: widget.altura,
                    width: widget.largura,
                    errorBuilder: (context, error, stackTrace) =>
                        _buildSemFoto(),
                  );
                } catch (e) {
                  return _buildSemFoto();
                }
              } else {
                return _buildSemFoto();
              }
            } else {
              return Center(
                child: SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor:
                        AlwaysStoppedAnimation<Color>(Constants.secondaryColor),
                  ),
                ),
              );
            }
          },
        ),
      ),
    );
  }

  Widget _buildSemFoto() {
    return Container(
      color: Colors.grey[200],
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.image_not_supported, size: 24, color: Colors.grey[400]),
            const SizedBox(height: 4),
            Text(
              'Sem Foto',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 10,
                  color: Colors.grey[500],
                  fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}
